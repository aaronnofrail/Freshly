package server

import (
	"context"
	"log/slog"
	"net/http"
	"os"
	"time"

	"github.com/freshly/api/internal/analytics"
	"github.com/freshly/api/internal/auth"
	"github.com/freshly/api/internal/catalog"
	"github.com/freshly/api/internal/config"
	"github.com/freshly/api/internal/db"
	"github.com/freshly/api/internal/expiry"
	"github.com/freshly/api/internal/households"
	"github.com/freshly/api/internal/httpx"
	"github.com/freshly/api/internal/inventory"
	"github.com/freshly/api/internal/middleware"
	"github.com/freshly/api/internal/notifications"
	"github.com/freshly/api/internal/scans"
	"github.com/freshly/api/internal/sync"
	"github.com/freshly/api/internal/users"
	"github.com/go-chi/chi/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// Handlers groups domain HTTP handlers mounted onto the API router.
type Handlers struct {
	Auth          *auth.Handler
	Users         *users.Handler
	Households    *households.Handler
	Catalog       *catalog.Handler
	Inventory     *inventory.Handler
	Expiry        *expiry.Handler
	Notifications *notifications.Handler
	Analytics     *analytics.Handler
	Sync          *sync.Handler
	Scans         *scans.Handler
}

// NewRouter constructs the root Chi router with middleware, probes, and /api/v1 routes.
func NewRouter(
	cfg *config.Config,
	logger *slog.Logger,
	pool *pgxpool.Pool,
	tokens *auth.TokenManager,
	h Handlers,
) http.Handler {
	r := chi.NewRouter()

	r.Use(middleware.RequestID)
	r.Use(middleware.Recoverer(logger))
	r.Use(middleware.CORS(cfg.CORSAllowedOrigins))
	r.Use(middleware.Logger(logger, cfg.ServiceName, cfg.AppEnv))

	healthz := makeHealthzHandler(cfg)
	readyz := makeReadyzHandler(cfg, pool)

	// Root health/readiness probes for container orchestrators
	r.Get("/healthz", healthz)
	r.Get("/readyz", readyz)

	r.Route("/api/v1", func(api chi.Router) {
		api.Get("/healthz", healthz)
		api.Get("/readyz", readyz)

		// Public & rate-limited auth endpoints
		api.Group(func(pub chi.Router) {
			pub.Use(middleware.RateLimitByIP(cfg.AuthRateLimitPerMin))
			if h.Auth != nil {
				h.Auth.RegisterPublicRoutes(pub, tokens)
			}
		})

		// Authenticated routes
		api.Group(func(priv chi.Router) {
			priv.Use(auth.Authenticate(tokens))
			if h.Auth != nil {
				h.Auth.RegisterProtectedRoutes(priv)
			}
			if h.Users != nil {
				h.Users.RegisterRoutes(priv)
			}
			if h.Households != nil {
				h.Households.RegisterRoutes(priv)
			}
			if h.Catalog != nil {
				h.Catalog.RegisterRoutes(priv)
			}
			if h.Inventory != nil {
				h.Inventory.RegisterRoutes(priv)
			}
			if h.Expiry != nil {
				h.Expiry.RegisterRoutes(priv)
			}
			if h.Notifications != nil {
				h.Notifications.RegisterRoutes(priv)
			}
			if h.Analytics != nil {
				h.Analytics.RegisterRoutes(priv)
			}
			if h.Sync != nil {
				h.Sync.RegisterRoutes(priv)
			}
			if h.Scans != nil {
				h.Scans.RegisterRoutes(priv)
			}
		})
	})

	return r
}

func makeHealthzHandler(cfg *config.Config) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		httpx.WriteJSON(w, r, http.StatusOK, map[string]any{
			"status":  "ok",
			"service": cfg.ServiceName,
			"version": cfg.Version,
		})
	}
}

func makeReadyzHandler(cfg *config.Config, pool *pgxpool.Pool) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		ctx, cancel := context.WithTimeout(r.Context(), 3*time.Second)
		defer cancel()

		checks := map[string]string{
			"database": "ok",
			"storage":  "ok",
		}
		ready := true

		if err := db.Ping(ctx, pool); err != nil {
			checks["database"] = "unavailable"
			ready = false
		} else if err := db.CheckSchemaReady(ctx, pool); err != nil {
			checks["database"] = "migrations_incomplete"
			ready = false
		}

		if err := os.MkdirAll(cfg.StorageLocalDir, 0o750); err != nil {
			checks["storage"] = "unavailable"
			ready = false
		}

		if !ready {
			httpx.WriteError(w, r, httpx.ServiceUnavailable("NOT_READY", "Service dependencies are not ready."))
			return
		}

		httpx.WriteJSON(w, r, http.StatusOK, map[string]any{
			"status": "ready",
			"checks": checks,
		})
	}
}
