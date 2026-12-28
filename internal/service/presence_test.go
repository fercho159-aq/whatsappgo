package service

import (
	"context"
	"encoding/json"
	"slices"
	"sync"
	"testing"
	"time"

	"github.com/shukiv/whatsappgo/internal/events"
	"github.com/shukiv/whatsappgo/internal/gateway"
)

type onlineGateway struct {
	gateway.Unavailable
	mu   sync.Mutex
	said []bool
}

func (g *onlineGateway) SetOnline(_ context.Context, online bool) error {
	g.mu.Lock()
	defer g.mu.Unlock()
	g.said = append(g.said, online)
	return nil
}

func (g *onlineGateway) heard() []bool {
	g.mu.Lock()
	defer g.mu.Unlock()
	return slices.Clone(g.said)
}

// The phone gets no notifications while the account is online, so it has to go
// offline with the last client in front, including one that just disappears.
func TestOnlineLastsAsLongAsAClientInFront(t *testing.T) {
	gw := &onlineGateway{}
	svc := New(nil, gw, events.New())
	defer svc.Close()
	set := func(ctx context.Context, params string) {
		t.Helper()
		if _, err := svc.Handle(ctx, "presence.set", json.RawMessage(params)); err != nil {
			t.Fatal(err)
		}
	}
	window, closeWindow := context.WithCancel(context.Background())
	defer closeWindow()
	terminal, closeTerminal := context.WithCancel(context.Background())
	defer closeTerminal()

	set(window, `{"online":false}`)
	set(window, `{"online":true}`)
	set(window, `{"online":true}`)
	set(terminal, `{"online":true}`)
	set(window, `{"online":false}`)
	if got := gw.heard(); !slices.Equal(got, []bool{true}) {
		t.Fatalf("with a client still in front WhatsApp was told %v, want only online", got)
	}
	closeTerminal()
	deadline := time.Now().Add(2 * time.Second)
	for !slices.Equal(gw.heard(), []bool{true, false}) {
		if time.Now().After(deadline) {
			t.Fatalf("the last client closed and WhatsApp was told %v", gw.heard())
		}
		time.Sleep(5 * time.Millisecond)
	}
	if _, err := svc.Handle(window, "presence.set", json.RawMessage(`{}`)); err == nil {
		t.Fatal("presence.set without online was accepted")
	}
}
