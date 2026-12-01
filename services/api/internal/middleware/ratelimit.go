package middleware

import (
	"net/http"
	"sync"
	"time"

	"github.com/freshly/api/internal/httpx"
)

type ipWindow struct {
	count   int
	resetAt time.Time
}

// RateLimitByIP enforces a per-IP fixed-window request limit over one minute.
// A non-positive limitPerMin disables rate limiting.
func RateLimitByIP(limitPerMin int) func(http.Handler) http.Handler {
	if limitPerMin <= 0 {
		return func(next http.Handler) http.Handler { return next }
	}

	var (
		mu      sync.Mutex
		clients = make(map[string]ipWindow)
	)

	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			ip := ClientIP(r)
			if ip == "" {
				ip = "unknown"
			}
			now := time.Now()

			mu.Lock()
			if len(clients) > 10000 {
				for k, v := range clients {
					if now.After(v.resetAt) {
						delete(clients, k)
					}
				}
			}
			entry, exists := clients[ip]
			if !exists || now.After(entry.resetAt) {
				entry = ipWindow{
					count:   0,
					resetAt: now.Add(time.Minute),
				}
			}
			entry.count++
			clients[ip] = entry
			allowed := entry.count <= limitPerMin
			mu.Unlock()

			if !allowed {
				httpx.WriteError(w, r, httpx.TooManyRequests("RATE_LIMIT_EXCEEDED", "Too many requests. Please try again later."))
				return
			}

			next.ServeHTTP(w, r)
		})
	}
}
