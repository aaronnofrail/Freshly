package config

import "testing"

func TestLoadUsesPlatformPortWhenHTTPAddrIsUnset(t *testing.T) {
	t.Setenv("APP_ENV", "development")
	t.Setenv("DATABASE_URL", "postgres://localhost/freshly")
	t.Setenv("JWT_SECRET", "local-test-secret")
	t.Setenv("HTTP_ADDR", "")
	t.Setenv("PORT", "9123")

	cfg, err := Load()
	if err != nil {
		t.Fatalf("Load() error = %v", err)
	}
	if cfg.HTTPAddr != ":9123" {
		t.Fatalf("HTTPAddr = %q, want %q", cfg.HTTPAddr, ":9123")
	}
}

func TestLoadKeepsLocalDefaultPortWhenPlatformPortIsUnset(t *testing.T) {
	t.Setenv("APP_ENV", "development")
	t.Setenv("DATABASE_URL", "postgres://localhost/freshly")
	t.Setenv("JWT_SECRET", "local-test-secret")
	t.Setenv("HTTP_ADDR", "")
	t.Setenv("PORT", "")

	cfg, err := Load()
	if err != nil {
		t.Fatalf("Load() error = %v", err)
	}
	if cfg.HTTPAddr != ":8080" {
		t.Fatalf("HTTPAddr = %q, want %q", cfg.HTTPAddr, ":8080")
	}
}
