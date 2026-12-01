package auth

import (
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"fmt"
)

const defaultTokenBytes = 32

// GenerateOpaqueToken creates a cryptographically random URL-safe token.
func GenerateOpaqueToken(numBytes int) (string, error) {
	if numBytes <= 0 {
		numBytes = defaultTokenBytes
	}
	buf := make([]byte, numBytes)
	if _, err := rand.Read(buf); err != nil {
		return "", fmt.Errorf("generate random token: %w", err)
	}
	return base64.RawURLEncoding.EncodeToString(buf), nil
}

// HashToken computes the SHA-256 hex digest of an opaque token for persistent storage.
func HashToken(rawToken string) string {
	sum := sha256.Sum256([]byte(rawToken))
	return hex.EncodeToString(sum[:])
}
