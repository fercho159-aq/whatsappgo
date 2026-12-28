package main

import (
	"testing"

	tea "github.com/charmbracelet/bubbletea"
)

// The account is online only while the terminal is in front, or the phone gets
// no notifications for as long as the program is left running.
func TestTheAccountIsOnlineOnlyWhileTheTerminalIsInFront(t *testing.T) {
	fake := newFakeDaemon()
	current := driveFake(t, fake, tea.BlurMsg{}, tea.FocusMsg{}, tea.BlurMsg{})
	said := fake.calls("presence.set")
	if len(said) != 3 {
		t.Fatalf("presence was set %d times, want 3: %v", len(said), said)
	}
	for i, want := range []bool{false, true, false} {
		if said[i].params["online"] != want {
			t.Fatalf("presence %d said online=%v, want %v", i, said[i].params["online"], want)
		}
	}

	// A change while the daemon is still being told is not lost.
	fake.forget()
	_, telling := current.Update(tea.FocusMsg{})
	if _, second := current.Update(tea.BlurMsg{}); second != nil {
		t.Fatal("two presences were on their way at once")
	}
	pump(t, current, do(telling))
	if said = fake.calls("presence.set"); len(said) != 2 || said[1].params["online"] != false {
		t.Fatalf("ended on %v, want offline", said)
	}
}
