package whatsapp

import (
	"context"
	"slices"
	"testing"

	"go.mau.fi/whatsmeow"
	"go.mau.fi/whatsmeow/types"
)

// A connection made with nobody at a window must say so: staying online is
// what keeps the phone from getting notifications.
func TestConnectingAnnouncesWhetherSomebodyIsThere(t *testing.T) {
	var sent []types.Presence
	var failure error
	c := &Client{sendPresence: func(_ context.Context, state types.Presence) error {
		sent = append(sent, state)
		return failure
	}}
	c.announcePresence()
	failure = whatsmeow.ErrNotConnected
	if err := c.SetOnline(context.Background(), true); err != nil {
		t.Fatalf("going online before connecting failed: %v", err)
	}
	failure = nil
	c.announcePresence()
	if err := c.SetOnline(context.Background(), false); err != nil {
		t.Fatal(err)
	}
	want := []types.Presence{types.PresenceUnavailable, types.PresenceAvailable, types.PresenceAvailable, types.PresenceUnavailable}
	if !slices.Equal(sent, want) {
		t.Fatalf("sent %v, want %v", sent, want)
	}
}
