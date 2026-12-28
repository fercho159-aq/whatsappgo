package gateway

import "context"

// OnlineSetter is optional for offline and test gateways.
type OnlineSetter interface {
	SetOnline(context.Context, bool) error
}
