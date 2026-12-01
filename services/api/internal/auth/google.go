package auth

import (
	"context"
	"crypto/rsa"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"math/big"
	"net/http"
	"slices"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

const defaultGoogleJWKSURL = "https://www.googleapis.com/oauth2/v3/certs"

var (
	// ErrGoogleAuthNotConfigured is returned when Google Sign-In is invoked without a client ID.
	ErrGoogleAuthNotConfigured = errors.New("google sign-in is not configured")
	// ErrInvalidGoogleToken is returned when Google ID token verification fails.
	ErrInvalidGoogleToken = errors.New("invalid google id token")
)

// GoogleClaims holds verified identity claims extracted from a Google ID token.
type GoogleClaims struct {
	Subject       string
	Email         string
	EmailVerified bool
	DisplayName   string
	AvatarURL     string
}

// GoogleTokenVerifier verifies a Google Sign-In ID token and returns normalized claims.
type GoogleTokenVerifier interface {
	VerifyIDToken(ctx context.Context, idToken string) (*GoogleClaims, error)
}

type googleJWTPayload struct {
	Email         string `json:"email"`
	EmailVerified bool   `json:"email_verified"`
	Name          string `json:"name"`
	Picture       string `json:"picture"`
	jwt.RegisteredClaims
}

type jwksResponse struct {
	Keys []jwkKey `json:"keys"`
}

type jwkKey struct {
	Kty string `json:"kty"`
	Kid string `json:"kid"`
	Use string `json:"use"`
	Alg string `json:"alg"`
	N   string `json:"n"`
	E   string `json:"e"`
}

// JWKSGoogleTokenVerifier verifies Google ID tokens locally against Google's RS256 JWKS endpoint.
type JWKSGoogleTokenVerifier struct {
	clientID   string
	jwksURL    string
	httpClient *http.Client

	mu          sync.RWMutex
	keys        map[string]*rsa.PublicKey
	expiresAt   time.Time
	lastRefresh time.Time
}

// NewJWKSGoogleTokenVerifier constructs a Google ID token verifier for the given OAuth client ID.
func NewJWKSGoogleTokenVerifier(clientID string) *JWKSGoogleTokenVerifier {
	return &JWKSGoogleTokenVerifier{
		clientID:   strings.TrimSpace(clientID),
		jwksURL:    defaultGoogleJWKSURL,
		httpClient: &http.Client{Timeout: 5 * time.Second},
		keys:       make(map[string]*rsa.PublicKey),
	}
}

// WithJWKSURL overrides the JWKS endpoint (primarily for testing).
func (v *JWKSGoogleTokenVerifier) WithJWKSURL(url string) *JWKSGoogleTokenVerifier {
	v.jwksURL = url
	return v
}

// VerifyIDToken validates signature, issuer, audience, expiry, and email verification status.
func (v *JWKSGoogleTokenVerifier) VerifyIDToken(ctx context.Context, idToken string) (*GoogleClaims, error) {
	if v.clientID == "" {
		return nil, ErrGoogleAuthNotConfigured
	}
	if strings.TrimSpace(idToken) == "" {
		return nil, ErrInvalidGoogleToken
	}

	var claims googleJWTPayload
	token, err := jwt.ParseWithClaims(
		idToken,
		&claims,
		func(t *jwt.Token) (any, error) {
			if t.Method != jwt.SigningMethodRS256 {
				return nil, fmt.Errorf("unexpected signing method: %v", t.Header["alg"])
			}
			kid, _ := t.Header["kid"].(string)
			if kid == "" {
				return nil, ErrInvalidGoogleToken
			}
			return v.getKey(ctx, kid)
		},
		jwt.WithAudience(v.clientID),
		jwt.WithValidMethods([]string{jwt.SigningMethodRS256.Alg()}),
		jwt.WithExpirationRequired(),
	)
	if err != nil || !token.Valid {
		return nil, ErrInvalidGoogleToken
	}

	if !slices.Contains([]string{"accounts.google.com", "https://accounts.google.com"}, claims.Issuer) {
		return nil, ErrInvalidGoogleToken
	}
	if strings.TrimSpace(claims.Subject) == "" || strings.TrimSpace(claims.Email) == "" {
		return nil, ErrInvalidGoogleToken
	}
	if !claims.EmailVerified {
		return nil, ErrInvalidGoogleToken
	}

	return &GoogleClaims{
		Subject:       strings.TrimSpace(claims.Subject),
		Email:         strings.ToLower(strings.TrimSpace(claims.Email)),
		EmailVerified: claims.EmailVerified,
		DisplayName:   strings.TrimSpace(claims.Name),
		AvatarURL:     strings.TrimSpace(claims.Picture),
	}, nil
}

func (v *JWKSGoogleTokenVerifier) getKey(ctx context.Context, kid string) (*rsa.PublicKey, error) {
	now := time.Now()
	v.mu.RLock()
	if now.Before(v.expiresAt) {
		if k, ok := v.keys[kid]; ok {
			v.mu.RUnlock()
			return k, nil
		}
	}
	v.mu.RUnlock()

	if err := v.refreshKeys(ctx); err != nil {
		return nil, err
	}

	v.mu.RLock()
	defer v.mu.RUnlock()
	k, ok := v.keys[kid]
	if !ok {
		return nil, ErrInvalidGoogleToken
	}
	return k, nil
}

func (v *JWKSGoogleTokenVerifier) refreshKeys(ctx context.Context) error {
	v.mu.Lock()
	defer v.mu.Unlock()

	now := time.Now()
	if now.Before(v.expiresAt) && now.Sub(v.lastRefresh) < 10*time.Second {
		return nil
	}

	req, err := http.NewRequestWithContext(ctx, http.MethodGet, v.jwksURL, nil)
	if err != nil {
		return err
	}
	resp, err := v.httpClient.Do(req)
	if err != nil {
		return fmt.Errorf("fetch google jwks: %w", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("google jwks status %d", resp.StatusCode)
	}

	var body jwksResponse
	if err := json.NewDecoder(resp.Body).Decode(&body); err != nil {
		return fmt.Errorf("decode google jwks: %w", err)
	}

	parsed := make(map[string]*rsa.PublicKey, len(body.Keys))
	for _, k := range body.Keys {
		if k.Kty != "RSA" || k.Kid == "" {
			continue
		}
		pub, err := parseRSAPublicKey(k.N, k.E)
		if err != nil {
			continue
		}
		parsed[k.Kid] = pub
	}
	if len(parsed) == 0 {
		return errors.New("no valid RSA keys in google jwks")
	}

	ttl := parseCacheControlMaxAge(resp.Header.Get("Cache-Control"))
	if ttl <= 0 {
		ttl = 5 * time.Minute
	}

	v.keys = parsed
	v.lastRefresh = now
	v.expiresAt = now.Add(ttl)
	return nil
}

func parseRSAPublicKey(nStr, eStr string) (*rsa.PublicKey, error) {
	nBytes, err := base64.RawURLEncoding.DecodeString(nStr)
	if err != nil {
		return nil, err
	}
	eBytes, err := base64.RawURLEncoding.DecodeString(eStr)
	if err != nil {
		return nil, err
	}
	n := new(big.Int).SetBytes(nBytes)
	var e int
	for _, b := range eBytes {
		e = e<<8 + int(b)
	}
	if e <= 0 {
		return nil, errors.New("invalid rsa exponent")
	}
	return &rsa.PublicKey{N: n, E: e}, nil
}

func parseCacheControlMaxAge(header string) time.Duration {
	for _, part := range strings.Split(header, ",") {
		part = strings.TrimSpace(part)
		if strings.HasPrefix(part, "max-age=") {
			secs, err := strconv.Atoi(strings.TrimPrefix(part, "max-age="))
			if err == nil && secs > 0 {
				return time.Duration(secs) * time.Second
			}
		}
	}
	return 0
}
