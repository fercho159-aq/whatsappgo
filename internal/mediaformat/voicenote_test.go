package mediaformat

import (
	"bytes"
	"encoding/binary"
	"math"
	"os"
	"path/filepath"
	"runtime"
	"testing"
)

// readOgg checks each page's checksum and order and returns the packets and
// the last position.
func readOgg(t *testing.T, data []byte) (packets [][]byte, position uint64) {
	t.Helper()
	for page := uint32(0); len(data) > 0; page++ {
		if len(data) < 27 || string(data[:4]) != "OggS" || binary.LittleEndian.Uint32(data[18:]) != page {
			t.Fatalf("page %d is not where it should be", page)
		}
		lacing := data[27 : 27+int(data[26])]
		size := 27 + len(lacing)
		body := data[size:]
		start, end := 0, 0
		for _, n := range lacing {
			end += int(n)
			if n < 255 {
				packets = append(packets, body[start:end])
				start = end
			}
		}
		size += end
		whole := bytes.Clone(data[:size])
		clear(whole[22:26])
		if got := binary.LittleEndian.Uint32(data[22:]); got != oggChecksum(whole) {
			t.Fatalf("page %d checksum = %x", page, got)
		}
		position = binary.LittleEndian.Uint64(data[6:])
		if last := data[5]&4 != 0; last != (size == len(data)) {
			t.Fatalf("page %d end mark = %v", page, last)
		}
		data = data[size:]
	}
	return packets, position
}

func cafChunk(name string, body []byte) []byte {
	return append(binary.BigEndian.AppendUint64([]byte(name), uint64(len(body))), body...)
}

func TestOggFromCAFKeepsEveryPacket(t *testing.T) {
	// 255 and 510 bytes need the extra, empty lacing value.
	sizes := []int{3, 255, 510, 700, 0}
	for range 120 {
		sizes = append(sizes, 104)
	}
	desc := binary.BigEndian.AppendUint64(nil, math.Float64bits(48000))
	desc = append(desc, "opus"...)
	for _, v := range []uint32{0, 0, 960, 1, 0} {
		desc = binary.BigEndian.AppendUint32(desc, v)
	}
	table := binary.BigEndian.AppendUint64(nil, uint64(len(sizes)))
	table = binary.BigEndian.AppendUint64(table, 119000)
	table = binary.BigEndian.AppendUint32(table, 312)
	table = binary.BigEndian.AppendUint32(table, 688)
	audio := make([]byte, 4)
	var want [][]byte
	for i, size := range sizes {
		if size > 127 {
			table = append(table, byte(size>>7)|0x80)
		}
		table = append(table, byte(size&0x7f))
		packet := bytes.Repeat([]byte{byte(i + 1)}, size)
		want = append(want, packet)
		audio = append(audio, packet...)
	}
	caf := append([]byte("caff\x00\x01\x00\x00"), cafChunk("desc", desc)...)
	caf = append(append(caf, cafChunk("pakt", table)...), cafChunk("data", audio)...)

	ogg, err := oggFromCAF(caf)
	if err != nil {
		t.Fatal(err)
	}
	packets, position := readOgg(t, ogg)
	if string(packets[0][:8]) != "OpusHead" || binary.LittleEndian.Uint16(packets[0][10:]) != 312 || string(packets[1][:8]) != "OpusTags" {
		t.Fatalf("headers = %q", packets[:2])
	}
	if len(packets) != len(want)+2 || position != 312+119000 {
		t.Fatalf("%d packets ending at %d", len(packets), position)
	}
	for i := range want {
		if !bytes.Equal(packets[i+2], want[i]) {
			t.Fatalf("packet %d changed", i)
		}
	}
	for cut := range caf {
		if cut < len(caf)-700 || cut > len(caf)-600 {
			_, _ = oggFromCAF(caf[:cut]) // a truncated file must not panic
		}
	}
}

func TestVoiceNoteConvertsARecording(t *testing.T) {
	dir := t.TempDir()
	ready := filepath.Join(dir, "ready.ogg")
	if got, err := VoiceNote(t.Context(), ready, dir); err != nil || got != ready {
		t.Fatalf("an Ogg recording became %q, %v", got, err)
	}
	if runtime.GOOS != "darwin" {
		t.Skip("only macOS records another format")
	}
	const samples = 48000
	wav := append([]byte("RIFF"), binary.LittleEndian.AppendUint32(nil, 36+samples*2)...)
	wav = append(wav, "WAVEfmt \x10\x00\x00\x00\x01\x00\x01\x00"...)
	wav = binary.LittleEndian.AppendUint32(wav, samples)
	wav = binary.LittleEndian.AppendUint32(wav, samples*2)
	wav = append(wav, 2, 0, 16, 0)
	wav = append(wav, "data"...)
	wav = binary.LittleEndian.AppendUint32(wav, samples*2)
	for i := range samples {
		wav = binary.LittleEndian.AppendUint16(wav, uint16(int16(8000*math.Sin(float64(i)*2*math.Pi*440/samples))))
	}
	source := filepath.Join(dir, "note.wav")
	if err := os.WriteFile(source, wav, 0o600); err != nil {
		t.Fatal(err)
	}
	note, err := VoiceNote(t.Context(), source, dir)
	if err != nil {
		t.Fatal(err)
	}
	data, err := os.ReadFile(note)
	if err != nil {
		t.Fatal(err)
	}
	packets, position := readOgg(t, data)
	if got := int(position) - int(binary.LittleEndian.Uint16(packets[0][10:])); got != samples {
		t.Fatalf("one second became %d samples", got)
	}
	if left, _ := filepath.Glob(filepath.Join(dir, "voice-*")); len(left) != 1 {
		t.Fatalf("working files left behind: %v", left)
	}
}
