package auth

import (
	"context"
	"time"

	"github.com/google/uuid"
)

const (
	ProviderEmailPassword = "EMAIL_PASSWORD"
	ProviderGoogle        = "GOOGLE"

	UserStatusActive      = "ACTIVE"
	UserStatusDeactivated = "DEACTIVATED"
	UserStatusDeleted     = "DELETED"
)

// User represents the public API user profile returned in auth responses.
type User struct {
	ID            uuid.UUID `json:"id"`
	Email         string    `json:"email"`
	DisplayName   string    `json:"display_name"`
	AvatarURL     *string   `json:"avatar_url"`
	EmailVerified bool      `json:"email_verified"`
	Status        string    `json:"status"`
	CreatedAt     time.Time `json:"created_at"`
	UpdatedAt     time.Time `json:"updated_at"`
}

// RegisterRequest matches OpenAPI RegisterRequest.
type RegisterRequest struct {
	Email       string `json:"email"`
	Password    string `json:"password"`
	DisplayName string `json:"display_name"`
}

// LoginRequest matches OpenAPI LoginRequest.
type LoginRequest struct {
	Email    string `json:"email"`
	Password string `json:"password"`
}

// GoogleAuthRequest matches OpenAPI GoogleAuthRequest.
type GoogleAuthRequest struct {
	IDToken string `json:"id_token"`
}

// RefreshTokenRequest matches OpenAPI RefreshTokenRequest.
type RefreshTokenRequest struct {
	RefreshToken string `json:"refresh_token"`
}

// LogoutRequest matches OpenAPI LogoutRequest.
type LogoutRequest struct {
	RefreshToken string `json:"refresh_token"`
	RevokeAll    bool   `json:"revoke_all"`
}

// VerifyEmailRequest matches OpenAPI VerifyEmailRequest.
type VerifyEmailRequest struct {
	Token string `json:"token"`
}

// ForgotPasswordRequest matches OpenAPI ForgotPasswordRequest.
type ForgotPasswordRequest struct {
	Email string `json:"email"`
}

// ResetPasswordRequest matches OpenAPI ResetPasswordRequest.
type ResetPasswordRequest struct {
	Token       string `json:"token"`
	NewPassword string `json:"new_password"`
}

// AuthResponse matches OpenAPI AuthResponse.
type AuthResponse struct {
	AccessToken  string `json:"access_token"`
	RefreshToken string `json:"refresh_token"`
	TokenType    string `json:"token_type"`
	ExpiresIn    int    `json:"expires_in"`
	User         User   `json:"user"`
}

// SessionMetadata captures non-sensitive request metadata for user_sessions.
type SessionMetadata struct {
	DeviceName *string
	IPAddress  *string
	UserAgent  *string
}

// VerificationNotifier delivers email verification tokens out-of-band without logging secrets.
type VerificationNotifier interface {
	SendEmailVerification(ctx context.Context, userID uuid.UUID, email, rawToken string, expiresAt time.Time) error
}

// PasswordResetNotifier delivers password reset tokens out-of-band without logging secrets.
type PasswordResetNotifier interface {
	SendPasswordReset(ctx context.Context, userID uuid.UUID, email, rawToken string, expiresAt time.Time) error
}

// dbUser is the internal database projection of a users row.
type dbUser struct {
	ID              uuid.UUID
	Email           string
	DisplayName     string
	AvatarURL       *string
	EmailVerifiedAt *time.Time
	Status          string
	CreatedAt       time.Time
	UpdatedAt       time.Time
}

func (u dbUser) toAPI() User {
	return User{
		ID:            u.ID,
		Email:         u.Email,
		DisplayName:   u.DisplayName,
		AvatarURL:     u.AvatarURL,
		EmailVerified: u.EmailVerifiedAt != nil,
		Status:        u.Status,
		CreatedAt:     u.CreatedAt.UTC(),
		UpdatedAt:     u.UpdatedAt.UTC(),
	}
}

type dbSession struct {
	ID               uuid.UUID
	UserID           uuid.UUID
	RefreshTokenHash string
	ExpiresAt        time.Time
	RevokedAt        *time.Time
}

type dbTokenRecord struct {
	ID        uuid.UUID
	UserID    uuid.UUID
	ExpiresAt time.Time
	UsedAt    *time.Time
}
