package mediaformat

import (
	"bytes"
	"context"
	"encoding/binary"
	"errors"
	"fmt"
	"math"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
)

// VoiceNote returns an Ogg Opus copy of a recording, the only form every
// WhatsApp client plays as a voice note. macOS records AAC: its converter
// encodes Opus but cannot write Ogg, so the packets are moved here. The copy
// is made in dir and belongs to the caller. Anywhere else, and for a recording
// that is Ogg already, path itself is returned.
func VoiceNote(ctx context.Context, path, dir string) (string, error) {
	if runtime.GOOS != "darwin" || strings.EqualFold(filepath.Ext(path), ".ogg") {
		return path, nil
	}
	work, err := os.MkdirTemp(dir, "voice-*")
	if err != nil {
		return "", err
	}
	defer os.RemoveAll(work)
	caf := filepath.Join(work, "note.caf")
	out, err := exec.CommandContext(ctx, "/usr/bin/afconvert", "-f", "caff", "-d", "opus@48000",
		"-c", "1", "-b", "32000", path, caf).CombinedOutput()
	if err != nil {
		return "", fmt.Errorf("convert voice note: %w: %s", err, bytes.TrimSpace(out))
	}
	data, err := os.ReadFile(caf)
	if err != nil {
		return "", err
	}
	ogg, err := oggFromCAF(data)
	if err != nil {
		return "", err
	}
	target, err := os.CreateTemp(dir, "voice-*.ogg")
	if err != nil {
		return "", err
	}
	_, err = target.Write(ogg)
	if err = errors.Join(err, target.Close()); err != nil {
		os.Remove(target.Name())
		return "", err
	}
	return target.Name(), nil
}

var errCAF = errors.New("unreadable Opus recording")

func oggFromCAF(data []byte) ([]byte, error) {
	if len(data) < 8 || string(data[:4]) != "caff" {
		return nil, errCAF
	}
	var desc, table, audio []byte
	for rest := data[8:]; len(rest) >= 12; {
		size := int64(binary.BigEndian.Uint64(rest[4:12]))
		name := string(rest[:4])
		rest = rest[12:]
		if size == -1 && name == "data" { // runs to the end of the file
			size = int64(len(rest))
		}
		if size < 0 || size > int64(len(rest)) {
			return nil, errCAF
		}
		switch name {
		case "desc":
			desc = rest[:size]
		case "pakt":
			table = rest[:size]
		case "data":
			audio = rest[:size]
		}
		rest = rest[size:]
	}
	if len(desc) < 32 || len(table) < 24 || len(audio) < 4 || string(desc[8:12]) != "opus" ||
		math.Float64frombits(binary.BigEndian.Uint64(desc)) != 48000 {
		return nil, errCAF
	}
	frames := uint64(binary.BigEndian.Uint32(desc[20:]))
	channels := binary.BigEndian.Uint32(desc[24:])
	count := binary.BigEndian.Uint64(table)
	valid := binary.BigEndian.Uint64(table[8:])
	priming := binary.BigEndian.Uint32(table[16:])
	if frames == 0 || channels < 1 || channels > 2 || count == 0 || priming > math.MaxUint16 {
		return nil, errCAF
	}
	table, audio = table[24:], audio[4:]

	head := append([]byte("OpusHead"), 1, byte(channels))
	head = binary.LittleEndian.AppendUint16(head, uint16(priming))
	head = binary.LittleEndian.AppendUint32(head, 48000)
	head = append(head, 0, 0, 0)
	tags := append([]byte("OpusTags"), 10, 0, 0, 0)
	tags = append(tags, "WhatsAppGo\x00\x00\x00\x00"...)
	w := oggWriter{}
	w.add(head)
	w.flush(0, false)
	w.add(tags)
	w.flush(0, false)

	for i := uint64(0); i < count; i++ {
		size := 0
		for {
			if len(table) == 0 || size > len(audio) {
				return nil, errCAF
			}
			b := table[0]
			table = table[1:]
			size = size<<7 | int(b&0x7f)
			if b&0x80 == 0 {
				break
			}
		}
		if size > len(audio) {
			return nil, errCAF
		}
		// About a second to a page, and never more than its table can hold.
		if len(w.lacing) >= 50 || len(w.lacing)+size/255+1 > 255 {
			w.flush(i*frames, false)
		}
		w.add(audio[:size])
		audio = audio[size:]
	}
	// The last position tells the player where the padding starts.
	w.flush(min(count*frames, uint64(priming)+valid), true)
	return w.out, nil
}

type oggWriter struct {
	out, lacing, body []byte
	page              uint32
}

func (w *oggWriter) add(packet []byte) {
	for n := len(packet); ; n -= 255 {
		w.lacing = append(w.lacing, byte(min(n, 255)))
		if n < 255 {
			break
		}
	}
	w.body = append(w.body, packet...)
}

func (w *oggWriter) flush(position uint64, last bool) {
	flags := byte(0)
	if w.page == 0 {
		flags = 2
	} else if last {
		flags = 4
	}
	page := append([]byte("OggS\x00"), flags)
	page = binary.LittleEndian.AppendUint64(page, position)
	page = binary.LittleEndian.AppendUint32(page, 1) // one stream in the file
	page = binary.LittleEndian.AppendUint32(page, w.page)
	page = append(page, 0, 0, 0, 0, byte(len(w.lacing)))
	page = append(append(page, w.lacing...), w.body...)
	binary.LittleEndian.PutUint32(page[22:], oggChecksum(page))
	w.out = append(w.out, page...)
	w.page++
	w.lacing, w.body = nil, nil
}

// oggChecksum is Ogg's own CRC-32: the usual polynomial with neither the bit
// reversal nor the inversion that hash/crc32 builds in.
func oggChecksum(page []byte) uint32 {
	var crc uint32
	for _, b := range page {
		crc ^= uint32(b) << 24
		for range 8 {
			if crc&(1<<31) != 0 {
				crc = crc<<1 ^ 0x04c11db7
			} else {
				crc <<= 1
			}
		}
	}
	return crc
}
