package config

import (
	"errors"
	"fmt"
	"os"
	"strconv"
	"strings"
	"time"
)

// Config holds runtime configuration for the Freshly API service.
type Config struct {
	AppEnv                string
	ServiceName           string
	Version               string
	HTTPAddr              string
	DatabaseURL           string
	DBMaxConns            int32
	DBMinConns            int32
	JWTSecret             string
	JWTIssuer             string
	JWTAccessTTL          time.Duration
	RefreshTokenTTL       time.Duration
	EmailVerificationTTL  time.Duration
	PasswordResetTTL      time.Duration
	HouseholdInvitationTTL time.Duration
	GoogleClientID        string
	CookieSecure          bool
	CookieDomain          string
	CORSAllowedOrigins    []string
	AuthRateLimitPerMin   int
	StorageLocalDir       string
	AIServiceURL          string
	AIServiceSecret       string
}

// Load reads configuration from environment variables and validates invariants.
func Load() (*Config, error) {
	cfg := &Config{
		AppEnv:                 getEnv("APP_ENV", "development"),
		ServiceName:            getEnv("APP_SERVICE_NAME", "freshly-api"),
		Version:                getEnv("APP_VERSION", "1.0.0"),
		HTTPAddr:               getEnv("HTTP_ADDR", ":"+getEnv("PORT", "8080")),
		DatabaseURL:            strings.TrimSpace(os.Getenv("DATABASE_URL")),
		JWTIssuer:              getEnv("JWT_ISSUER", "freshly-api"),
		JWTSecret:              os.Getenv("JWT_SECRET"),
		GoogleClientID:         strings.TrimSpace(os.Getenv("GOOGLE_CLIENT_ID")),
		CookieDomain:           strings.TrimSpace(os.Getenv("COOKIE_DOMAIN")),
		StorageLocalDir:        getEnv("STORAGE_LOCAL_DIR", "./var/storage"),
		AIServiceURL:           getEnv("AI_SERVICE_URL", "http://127.0.0.1:8001"),
		AIServiceSecret:        os.Getenv("AI_SERVICE_SECRET"),
	}

	var err error
	if cfg.DBMaxConns, err = getEnvInt32("DB_MAX_CONNS", 20); err != nil {
		return nil, err
	}
	if cfg.DBMinConns, err = getEnvInt32("DB_MIN_CONNS", 2); err != nil {
		return nil, err
	}
	if cfg.JWTAccessTTL, err = getEnvDuration("JWT_ACCESS_TTL", 15*time.Minute); err != nil {
		return nil, err
	}
	if cfg.RefreshTokenTTL, err = getEnvDuration("REFRESH_TOKEN_TTL", 30*24*time.Hour); err != nil {
		return nil, err
	}
	if cfg.EmailVerificationTTL, err = getEnvDuration("EMAIL_VERIFICATION_TTL", 24*time.Hour); err != nil {
		return nil, err
	}
	if cfg.PasswordResetTTL, err = getEnvDuration("PASSWORD_RESET_TTL", 1*time.Hour); err != nil {
		return nil, err
	}
	if cfg.HouseholdInvitationTTL, err = getEnvDuration("HOUSEHOLD_INVITATION_TTL", 7*24*time.Hour); err != nil {
		return nil, err
	}
	if cfg.CookieSecure, err = getEnvBool("COOKIE_SECURE", cfg.IsProductionLike()); err != nil {
		return nil, err
	}
	if cfg.AuthRateLimitPerMin, err = getEnvInt("AUTH_RATE_LIMIT_PER_MIN", 60); err != nil {
		return nil, err
	}

	origins := getEnv("CORS_ALLOWED_ORIGINS", "http://localhost:3000")
	for _, o := range strings.Split(origins, ",") {
		trimmed := strings.TrimSpace(o)
		if trimmed != "" {
			cfg.CORSAllowedOrigins = append(cfg.CORSAllowedOrigins, trimmed)
		}
	}

	if err := cfg.Validate(); err != nil {
		return nil, err
	}
	return cfg, nil
}

// IsProductionLike returns true for staging and production environments.
func (c *Config) IsProductionLike() bool {
	env := strings.ToLower(strings.TrimSpace(c.AppEnv))
	return env == "production" || env == "staging"
}

// Validate checks mandatory configuration fields.
func (c *Config) Validate() error {
	if c.DatabaseURL == "" {
		return errors.New("DATABASE_URL is required")
	}
	if c.IsProductionLike() {
		if len(strings.TrimSpace(c.JWTSecret)) < 32 {
			return errors.New("JWT_SECRET must be at least 32 characters in staging/production")
		}
	} else if strings.TrimSpace(c.JWTSecret) == "" {
		c.JWTSecret = "freshly-local-dev-jwt-secret-change-me"
	}
	if c.JWTAccessTTL <= 0 {
		return errors.New("JWT_ACCESS_TTL must be positive")
	}
	if c.RefreshTokenTTL <= 0 {
		return errors.New("REFRESH_TOKEN_TTL must be positive")
	}
	if c.DBMaxConns < 1 || c.DBMinConns < 0 || c.DBMinConns > c.DBMaxConns {
		return errors.New("invalid DB pool connection bounds")
	}
	return nil
}

func getEnv(key, fallback string) string {
	if v := strings.TrimSpace(os.Getenv(key)); v != "" {
		return v
	}
	return fallback
}

func getEnvDuration(key string, fallback time.Duration) (time.Duration, error) {
	v := strings.TrimSpace(os.Getenv(key))
	if v == "" {
		return fallback, nil
	}
	d, err := time.ParseDuration(v)
	if err != nil {
		return 0, fmt.Errorf("invalid duration for %s: %w", key, err)
	}
	return d, nil
}

func getEnvInt(key string, fallback int) (int, error) {
	v := strings.TrimSpace(os.Getenv(key))
	if v == "" {
		return fallback, nil
	}
	n, err := strconv.Atoi(v)
	if err != nil {
		return 0, fmt.Errorf("invalid integer for %s: %w", key, err)
	}
	return n, nil
}

func getEnvInt32(key string, fallback int32) (int32, error) {
	v := strings.TrimSpace(os.Getenv(key))
	if v == "" {
		return fallback, nil
	}
	n, err := strconv.ParseInt(v, 10, 32)
	if err != nil {
		return 0, fmt.Errorf("invalid int32 for %s: %w", key, err)
	}
	return int32(n), nil
}

func getEnvBool(key string, fallback bool) (bool, error) {
	v := strings.TrimSpace(os.Getenv(key))
	if v == "" {
		return fallback, nil
	}
	b, err := strconv.ParseBool(v)
	if err != nil {
		return false, fmt.Errorf("invalid boolean for %s: %w", key, err)
	}
	return b, nil
}
