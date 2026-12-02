package main

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/freshly/api/internal/analytics"
	"github.com/freshly/api/internal/auth"
	"github.com/freshly/api/internal/catalog"
	"github.com/freshly/api/internal/config"
	"github.com/freshly/api/internal/db"
	"github.com/freshly/api/internal/expiry"
	"github.com/freshly/api/internal/households"
	"github.com/freshly/api/internal/inventory"
	"github.com/freshly/api/internal/notifications"
	"github.com/freshly/api/internal/scans"
	"github.com/freshly/api/internal/server"
	freshlysync "github.com/freshly/api/internal/sync"
	"github.com/freshly/api/internal/users"
)

func main() {
	logger := slog.New(slog.NewJSONHandler(os.Stdout, &slog.HandlerOptions{Level: slog.LevelInfo}))
	slog.SetDefault(logger)

	cfg, err := config.Load()
	if err != nil {
		logger.Error("failed to load configuration", "error", err)
		os.Exit(1)
	}

	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	pool, err := db.NewPool(ctx, db.PoolConfig{
		DatabaseURL: cfg.DatabaseURL,
		MaxConns:    cfg.DBMaxConns,
		MinConns:    cfg.DBMinConns,
	})
	if err != nil {
		logger.Error("failed to connect to PostgreSQL", "error", err)
		os.Exit(1)
	}
	defer pool.Close()

	if err := db.VerifyNonSuperuserRole(ctx, pool); err != nil {
		logger.Warn("database role check warning", "error", err)
	}

	tokens, err := auth.NewTokenManager(cfg.JWTSecret, cfg.JWTIssuer, cfg.JWTAccessTTL)
	if err != nil {
		logger.Error("failed to initialize token manager", "error", err)
		os.Exit(1)
	}

	authSvc, err := auth.NewService(auth.ServiceDeps{
		Pool:   pool,
		Config: cfg,
		Tokens: tokens,
	})
	if err != nil {
		logger.Error("failed to initialize auth service", "error", err)
		os.Exit(1)
	}

	usersSvc, err := users.NewService(pool)
	if err != nil {
		logger.Error("failed to initialize users service", "error", err)
		os.Exit(1)
	}

	householdsSvc, err := households.NewService(pool, cfg, nil)
	if err != nil {
		logger.Error("failed to initialize households service", "error", err)
		os.Exit(1)
	}

	catalogSvc, err := catalog.NewService(pool)
	if err != nil {
		logger.Error("failed to initialize catalog service", "error", err)
		os.Exit(1)
	}

	inventorySvc, err := inventory.NewService(pool)
	if err != nil {
		logger.Error("failed to initialize inventory service", "error", err)
		os.Exit(1)
	}
	expirySvc, err := expiry.NewService(pool)
	if err != nil {
		logger.Error("failed to initialize expiry service", "error", err)
		os.Exit(1)
	}
	inventorySvc.SetEvaluator(expirySvc)
	notificationsSvc, err := notifications.NewService(pool)
	if err != nil {
		logger.Error("failed to initialize notifications service", "error", err)
		os.Exit(1)
	}
	analyticsSvc, err := analytics.NewService(pool)
	if err != nil {
		logger.Error("failed to initialize analytics service", "error", err)
		os.Exit(1)
	}
	syncSvc, err := freshlysync.NewService(pool)
	if err != nil {
		logger.Error("failed to initialize sync service", "error", err)
		os.Exit(1)
	}
	scansSvc, err := scans.NewService(pool, cfg.StorageLocalDir, inventorySvc)
	if err != nil {
		logger.Error("failed to initialize scans service", "error", err)
		os.Exit(1)
	}

	router := server.NewRouter(cfg, logger, pool, tokens, server.Handlers{
		Auth:          auth.NewHandler(authSvc, cfg),
		Users:         users.NewHandler(usersSvc),
		Households:    households.NewHandler(householdsSvc),
		Catalog:       catalog.NewHandler(catalogSvc),
		Inventory:     inventory.NewHandler(inventorySvc),
		Expiry:        expiry.NewHandler(expirySvc),
		Notifications: notifications.NewHandler(notificationsSvc),
		Analytics:     analytics.NewHandler(analyticsSvc),
		Sync:          freshlysync.NewHandler(syncSvc),
		Scans:         scans.NewHandler(scansSvc),
	})

	srv := &http.Server{
		Addr:              cfg.HTTPAddr,
		Handler:           router,
		ReadHeaderTimeout: 10 * time.Second,
		ReadTimeout:       30 * time.Second,
		WriteTimeout:      30 * time.Second,
		IdleTimeout:       60 * time.Second,
	}

	errCh := make(chan error, 1)
	go func() {
		logger.Info("starting Freshly API server", "addr", cfg.HTTPAddr, "env", cfg.AppEnv)
		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			errCh <- err
		}
	}()

	select {
	case <-ctx.Done():
		logger.Info("shutting down Freshly API server")
		shutdownCtx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		if err := srv.Shutdown(shutdownCtx); err != nil {
			logger.Error("server shutdown error", "error", err)
		}
	case err := <-errCh:
		logger.Error("server error", "error", err)
		os.Exit(1)
	}
}
