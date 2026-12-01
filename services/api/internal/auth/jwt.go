package auth

import (
	"errors"
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/freshly/api/internal/httpx"
	"github.com/freshly/api/internal/middleware"
	"github.com/golang-jwt/jwt/v5"
	"github.com/google/uuid"
)

var (
	// ErrInvalidToken indicates an expired, malformed, or untrusted JWT.
	ErrInvalidToken = errors.New("invalid or expired access token")
)

// TokenManager mints and verifies HS256 JWT access tokens.
type TokenManager struct {
	secret    []byte
	issuer    string
	accessTTL time.Duration
}

// NewTokenManager constructs a TokenManager with validated signing parameters.
func NewTokenManager(secret, issuer string, accessTTL time.Duration) (*TokenManager, error) {
	if strings.TrimSpace(secret) == "" {
		return nil, errors.New("jwt secret cannot be empty")
	}
	if strings.TrimSpace(issuer) == "" {
		issuer = "freshly-api"
	}
	if accessTTL <= 0 {
		return nil, errors.New("jwt access TTL must be positive")
	}
	return &TokenManager{
		secret:    []byte(secret),
		issuer:    issuer,
		accessTTL: accessTTL,
	}, nil
}

// MintAccessToken issues a signed JWT access token for userID.
func (m *TokenManager) MintAccessToken(userID uuid.UUID) (string, int, error) {
	if userID == uuid.Nil {
		return "", 0, errors.New("cannot mint token for nil user ID")
	}
	now := time.Now().UTC()
	exp := now.Add(m.accessTTL)
	claims := jwt.RegisteredClaims{
		Issuer:    m.issuer,
		Subject:   userID.String(),
		ID:        uuid.NewString(),
		IssuedAt:  jwt.NewNumericDate(now),
		NotBefore: jwt.NewNumericDate(now),
		ExpiresAt: jwt.NewNumericDate(exp),
	}
	tok := jwt.NewWithClaims(jwt.SigningMethodHS256, claims)
	signed, err := tok.SignedString(m.secret)
	if err != nil {
		return "", 0, fmt.Errorf("sign access token: %w", err)
	}
	return signed, int(m.accessTTL.Seconds()), nil
}

// ParseAccessToken validates a JWT access token and extracts the subject user UUID.
func (m *TokenManager) ParseAccessToken(tokenString string) (uuid.UUID, error) {
	if strings.TrimSpace(tokenString) == "" {
		return uuid.Nil, ErrInvalidToken
	}
	var claims jwt.RegisteredClaims
	parsed, err := jwt.ParseWithClaims(
		tokenString,
		&claims,
		func(t *jwt.Token) (any, error) {
			if t.Method != jwt.SigningMethodHS256 {
				return nil, fmt.Errorf("unexpected signing method: %v", t.Header["alg"])
			}
			return m.secret, nil
		},
		jwt.WithIssuer(m.issuer),
		jwt.WithValidMethods([]string{jwt.SigningMethodHS256.Alg()}),
		jwt.WithExpirationRequired(),
	)
	if err != nil || !parsed.Valid {
		return uuid.Nil, ErrInvalidToken
	}

	userID, err := uuid.Parse(claims.Subject)
	if err != nil || userID == uuid.Nil {
		return uuid.Nil, ErrInvalidToken
	}
	return userID, nil
}

// Authenticate requires a valid Bearer JWT access token and injects the user ID into context.
func Authenticate(tm *TokenManager) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			rawToken, ok := extractBearerToken(r.Header.Get("Authorization"))
			if !ok {
				httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Missing or invalid authorization header."))
				return
			}
			userID, err := tm.ParseAccessToken(rawToken)
			if err != nil {
				httpx.WriteError(w, r, httpx.Unauthorized("INVALID_ACCESS_TOKEN", "Access token is invalid or expired."))
				return
			}
			ctx := middleware.WithUserID(r.Context(), userID)
			next.ServeHTTP(w, r.WithContext(ctx))
		})
	}
}

// OptionalAuthenticate validates a Bearer token if provided, without requiring one.
func OptionalAuthenticate(tm *TokenManager) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			authHeader := strings.TrimSpace(r.Header.Get("Authorization"))
			if authHeader == "" {
				next.ServeHTTP(w, r)
				return
			}
			rawToken, ok := extractBearerToken(authHeader)
			if !ok {
				httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Invalid authorization header."))
				return
			}
			userID, err := tm.ParseAccessToken(rawToken)
			if err != nil {
				httpx.WriteError(w, r, httpx.Unauthorized("INVALID_ACCESS_TOKEN", "Access token is invalid or expired."))
				return
			}
			ctx := middleware.WithUserID(r.Context(), userID)
			next.ServeHTTP(w, r.WithContext(ctx))
		})
	}
}

func extractBearerToken(header string) (string, bool) {
	parts := strings.Fields(strings.TrimSpace(header))
	if len(parts) != 2 || !strings.EqualFold(parts[0], "Bearer") {
		return "", false
	}
	if parts[1] == "" {
		return "", false
	}
	return parts[1], true
}
