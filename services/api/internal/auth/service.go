package auth

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/freshly/api/internal/config"
	"github.com/freshly/api/internal/db"
	"github.com/freshly/api/internal/httpx"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// InvitationNotifier delivers household invitation tokens out-of-band.
// Defined alongside auth notifiers for shared out-of-band delivery hooks.
type NoopNotifier struct{}

func (NoopNotifier) SendEmailVerification(context.Context, uuid.UUID, string, string, time.Time) error {
	return nil
}

func (NoopNotifier) SendPasswordReset(context.Context, uuid.UUID, string, string, time.Time) error {
	return nil
}

// Service implements authentication, token rotation, verification, and password reset.
type Service struct {
	pool                  *pgxpool.Pool
	cfg                   *config.Config
	tokens                *TokenManager
	googleVerifier        GoogleTokenVerifier
	verificationNotifier  VerificationNotifier
	passwordResetNotifier PasswordResetNotifier
}

// ServiceDeps holds optional and required dependencies for the auth Service.
type ServiceDeps struct {
	Pool                  *pgxpool.Pool
	Config                *config.Config
	Tokens                *TokenManager
	GoogleVerifier        GoogleTokenVerifier
	VerificationNotifier  VerificationNotifier
	PasswordResetNotifier PasswordResetNotifier
}

// NewService constructs an auth Service with safe defaults for optional notifiers.
func NewService(deps ServiceDeps) (*Service, error) {
	if deps.Pool == nil {
		return nil, errors.New("auth service requires database pool")
	}
	if deps.Config == nil {
		return nil, errors.New("auth service requires config")
	}
	if deps.Tokens == nil {
		return nil, errors.New("auth service requires token manager")
	}
	vNotifier := deps.VerificationNotifier
	if vNotifier == nil {
		vNotifier = NoopNotifier{}
	}
	pNotifier := deps.PasswordResetNotifier
	if pNotifier == nil {
		pNotifier = NoopNotifier{}
	}
	gVerifier := deps.GoogleVerifier
	if gVerifier == nil {
		gVerifier = NewJWKSGoogleTokenVerifier(deps.Config.GoogleClientID)
	}
	return &Service{
		pool:                  deps.Pool,
		cfg:                   deps.Config,
		tokens:                deps.Tokens,
		googleVerifier:        gVerifier,
		verificationNotifier:  vNotifier,
		passwordResetNotifier: pNotifier,
	}, nil
}

// Register creates a new email/password account, issues a verification token, and opens a session.
func (s *Service) Register(ctx context.Context, req RegisterRequest, meta SessionMetadata) (*AuthResponse, error) {
	email := httpx.NormalizeEmail(req.Email)
	displayName := strings.TrimSpace(req.DisplayName)

	var details []httpx.ErrorDetail
	if !httpx.ValidateEmail(email) {
		details = append(details, httpx.FieldError("email", "INVALID_EMAIL", "must be a valid email address"))
	}
	if len(req.Password) < 8 || len(req.Password) > 128 {
		details = append(details, httpx.FieldError("password", "INVALID_PASSWORD", "password must be between 8 and 128 characters"))
	}
	if displayName == "" || len(displayName) > 120 {
		details = append(details, httpx.FieldError("display_name", "INVALID_DISPLAY_NAME", "display_name must be between 1 and 120 characters"))
	}
	if len(details) > 0 {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}

	secretHash, err := HashPassword(req.Password)
	if err != nil {
		return nil, httpx.InternalError(err)
	}

	rawVerifyToken, err := GenerateOpaqueToken(32)
	if err != nil {
		return nil, httpx.InternalError(err)
	}
	rawRefreshToken, err := GenerateOpaqueToken(32)
	if err != nil {
		return nil, httpx.InternalError(err)
	}

	now := time.Now().UTC()
	verifyExpiresAt := now.Add(s.cfg.EmailVerificationTTL)
	refreshExpiresAt := now.Add(s.cfg.RefreshTokenTTL)

	var user dbUser
	err = db.WithTx(ctx, s.pool, func(tx pgx.Tx) error {
		err := tx.QueryRow(ctx, `
			INSERT INTO users (email, display_name, status)
			VALUES ($1, $2, 'ACTIVE')
			RETURNING id, email, display_name, avatar_url, email_verified_at, status, created_at, updated_at
		`, email, displayName).Scan(
			&user.ID, &user.Email, &user.DisplayName, &user.AvatarURL,
			&user.EmailVerifiedAt, &user.Status, &user.CreatedAt, &user.UpdatedAt,
		)
		if err != nil {
			if db.IsUniqueViolation(err, "uq_users_email") || db.IsUniqueViolation(err, "") {
				return httpx.Conflict("EMAIL_ALREADY_EXISTS", "An account with this email already exists.")
			}
			return httpx.InternalError(fmt.Errorf("insert user: %w", err))
		}

		if _, err := tx.Exec(ctx, `
			INSERT INTO auth_identities (user_id, provider, secret_hash)
			VALUES ($1, $2, $3)
		`, user.ID, ProviderEmailPassword, secretHash); err != nil {
			return httpx.InternalError(fmt.Errorf("insert auth identity: %w", err))
		}

		if _, err := tx.Exec(ctx, `
			INSERT INTO email_verification_tokens (user_id, token_hash, expires_at)
			VALUES ($1, $2, $3)
		`, user.ID, HashToken(rawVerifyToken), verifyExpiresAt); err != nil {
			return httpx.InternalError(fmt.Errorf("insert email verification token: %w", err))
		}

		if err := insertSessionTx(ctx, tx, user.ID, HashToken(rawRefreshToken), refreshExpiresAt, meta); err != nil {
			return httpx.InternalError(err)
		}

		return nil
	})
	if err != nil {
		return nil, err
	}

	// Best-effort out-of-band notification (never fail registration if mailer is transient).
	_ = s.verificationNotifier.SendEmailVerification(ctx, user.ID, user.Email, rawVerifyToken, verifyExpiresAt)

	return s.buildAuthResponse(user, rawRefreshToken)
}

// Login authenticates an existing email/password user and creates a session.
func (s *Service) Login(ctx context.Context, req LoginRequest, meta SessionMetadata) (*AuthResponse, error) {
	email := httpx.NormalizeEmail(req.Email)
	var details []httpx.ErrorDetail
	if !httpx.ValidateEmail(email) {
		details = append(details, httpx.FieldError("email", "INVALID_EMAIL", "must be a valid email address"))
	}
	if req.Password == "" {
		details = append(details, httpx.FieldError("password", "REQUIRED", "password is required"))
	}
	if len(details) > 0 {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}

	var user dbUser
	var secretHash *string
	err := s.pool.QueryRow(ctx, `
		SELECT u.id, u.email, u.display_name, u.avatar_url, u.email_verified_at, u.status, u.created_at, u.updated_at,
		       ai.secret_hash
		FROM users u
		LEFT JOIN auth_identities ai
		  ON ai.user_id = u.id AND ai.provider = $2
		WHERE u.email = $1
		LIMIT 1
	`, email, ProviderEmailPassword).Scan(
		&user.ID, &user.Email, &user.DisplayName, &user.AvatarURL,
		&user.EmailVerifiedAt, &user.Status, &user.CreatedAt, &user.UpdatedAt,
		&secretHash,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			DummyVerify(req.Password)
			return nil, httpx.Unauthorized("INVALID_CREDENTIALS", "Invalid email or password.")
		}
		return nil, httpx.InternalError(fmt.Errorf("query login user: %w", err))
	}

	if secretHash == nil || *secretHash == "" {
		DummyVerify(req.Password)
		return nil, httpx.Unauthorized("INVALID_CREDENTIALS", "Invalid email or password.")
	}

	ok, err := VerifyPassword(req.Password, *secretHash)
	if err != nil || !ok {
		return nil, httpx.Unauthorized("INVALID_CREDENTIALS", "Invalid email or password.")
	}

	if user.Status != UserStatusActive {
		return nil, httpx.Unauthorized("ACCOUNT_INACTIVE", "Account is deactivated or deleted.")
	}

	rawRefreshToken, err := GenerateOpaqueToken(32)
	if err != nil {
		return nil, httpx.InternalError(err)
	}
	refreshExpiresAt := time.Now().UTC().Add(s.cfg.RefreshTokenTTL)

	if err := db.WithTx(ctx, s.pool, func(tx pgx.Tx) error {
		return insertSessionTx(ctx, tx, user.ID, HashToken(rawRefreshToken), refreshExpiresAt, meta)
	}); err != nil {
		return nil, httpx.InternalError(err)
	}

	return s.buildAuthResponse(user, rawRefreshToken)
}

// LoginWithGoogle verifies a Google ID token and signs in or registers the user.
func (s *Service) LoginWithGoogle(ctx context.Context, req GoogleAuthRequest, meta SessionMetadata) (*AuthResponse, error) {
	idToken := strings.TrimSpace(req.IDToken)
	if len(idToken) < 10 {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.",
			httpx.FieldError("id_token", "INVALID_ID_TOKEN", "id_token is required"))
	}

	claims, err := s.googleVerifier.VerifyIDToken(ctx, idToken)
	if err != nil {
		if errors.Is(err, ErrGoogleAuthNotConfigured) {
			return nil, httpx.ServiceUnavailable("GOOGLE_AUTH_UNAVAILABLE", "Google Sign-In is not configured on this server.")
		}
		return nil, httpx.Unauthorized("INVALID_GOOGLE_TOKEN", "Google ID token verification failed.")
	}

	email := httpx.NormalizeEmail(claims.Email)
	if !httpx.ValidateEmail(email) || !claims.EmailVerified {
		return nil, httpx.Unauthorized("INVALID_GOOGLE_TOKEN", "Google account email must be verified.")
	}

	displayName := strings.TrimSpace(claims.DisplayName)
	if displayName == "" {
		displayName = strings.Split(email, "@")[0]
	}
	if len(displayName) > 120 {
		displayName = displayName[:120]
	}

	var avatarPtr *string
	if strings.TrimSpace(claims.AvatarURL) != "" && httpx.ValidateHTTPURL(claims.AvatarURL) {
		av := strings.TrimSpace(claims.AvatarURL)
		avatarPtr = &av
	}

	rawRefreshToken, err := GenerateOpaqueToken(32)
	if err != nil {
		return nil, httpx.InternalError(err)
	}
	refreshExpiresAt := time.Now().UTC().Add(s.cfg.RefreshTokenTTL)

	var user dbUser
	err = db.WithTx(ctx, s.pool, func(tx pgx.Tx) error {
		// 1. Try existing GOOGLE identity by provider_subject.
		err := tx.QueryRow(ctx, `
			SELECT u.id, u.email, u.display_name, u.avatar_url, u.email_verified_at, u.status, u.created_at, u.updated_at
			FROM auth_identities ai
			JOIN users u ON u.id = ai.user_id
			WHERE ai.provider = $1 AND ai.provider_subject = $2
			FOR UPDATE OF u
		`, ProviderGoogle, claims.Subject).Scan(
			&user.ID, &user.Email, &user.DisplayName, &user.AvatarURL,
			&user.EmailVerifiedAt, &user.Status, &user.CreatedAt, &user.UpdatedAt,
		)
		if err != nil && !errors.Is(err, pgx.ErrNoRows) {
			return httpx.InternalError(fmt.Errorf("lookup google identity: %w", err))
		}

		if errors.Is(err, pgx.ErrNoRows) {
			// 2. Try linking to an existing account with the same verified email.
			err = tx.QueryRow(ctx, `
				SELECT id, email, display_name, avatar_url, email_verified_at, status, created_at, updated_at
				FROM users
				WHERE email = $1
				FOR UPDATE
			`, email).Scan(
				&user.ID, &user.Email, &user.DisplayName, &user.AvatarURL,
				&user.EmailVerifiedAt, &user.Status, &user.CreatedAt, &user.UpdatedAt,
			)
			if err != nil && !errors.Is(err, pgx.ErrNoRows) {
				return httpx.InternalError(fmt.Errorf("lookup user by email: %w", err))
			}

			if errors.Is(err, pgx.ErrNoRows) {
				// 3. Create new verified user + GOOGLE identity.
				if err := tx.QueryRow(ctx, `
					INSERT INTO users (email, display_name, avatar_url, email_verified_at, status)
					VALUES ($1, $2, $3, now(), 'ACTIVE')
					RETURNING id, email, display_name, avatar_url, email_verified_at, status, created_at, updated_at
				`, email, displayName, avatarPtr).Scan(
					&user.ID, &user.Email, &user.DisplayName, &user.AvatarURL,
					&user.EmailVerifiedAt, &user.Status, &user.CreatedAt, &user.UpdatedAt,
				); err != nil {
					return httpx.InternalError(fmt.Errorf("insert google user: %w", err))
				}
			} else {
				if user.Status != UserStatusActive {
					return httpx.Unauthorized("ACCOUNT_INACTIVE", "Account is deactivated or deleted.")
				}
				if err := tx.QueryRow(ctx, `
					UPDATE users
					SET email_verified_at = COALESCE(email_verified_at, now()),
					    avatar_url = COALESCE(avatar_url, $2)
					WHERE id = $1
					RETURNING id, email, display_name, avatar_url, email_verified_at, status, created_at, updated_at
				`, user.ID, avatarPtr).Scan(
					&user.ID, &user.Email, &user.DisplayName, &user.AvatarURL,
					&user.EmailVerifiedAt, &user.Status, &user.CreatedAt, &user.UpdatedAt,
				); err != nil {
					return httpx.InternalError(fmt.Errorf("update google user: %w", err))
				}
			}

			if _, err := tx.Exec(ctx, `
				INSERT INTO auth_identities (user_id, provider, provider_subject)
				VALUES ($1, $2, $3)
				ON CONFLICT (user_id, provider) DO UPDATE
				SET provider_subject = EXCLUDED.provider_subject
			`, user.ID, ProviderGoogle, claims.Subject); err != nil {
				return httpx.InternalError(fmt.Errorf("upsert google auth identity: %w", err))
			}
		} else if user.Status != UserStatusActive {
			return httpx.Unauthorized("ACCOUNT_INACTIVE", "Account is deactivated or deleted.")
		}

		if err := insertSessionTx(ctx, tx, user.ID, HashToken(rawRefreshToken), refreshExpiresAt, meta); err != nil {
			return httpx.InternalError(err)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}

	return s.buildAuthResponse(user, rawRefreshToken)
}

// Refresh rotates a valid refresh token and issues a new access + refresh token pair.
// Reuse of an already-revoked refresh token revokes all active sessions for that user.
func (s *Service) Refresh(ctx context.Context, rawRefreshToken string, meta SessionMetadata) (*AuthResponse, error) {
	rawRefreshToken = strings.TrimSpace(rawRefreshToken)
	if len(rawRefreshToken) < 10 {
		return nil, httpx.Unauthorized("INVALID_REFRESH_TOKEN", "Refresh token is missing or invalid.")
	}

	tokenHash := HashToken(rawRefreshToken)
	newRefreshToken, err := GenerateOpaqueToken(32)
	if err != nil {
		return nil, httpx.InternalError(err)
	}
	now := time.Now().UTC()
	newExpiresAt := now.Add(s.cfg.RefreshTokenTTL)

	var user dbUser
	err = db.WithTx(ctx, s.pool, func(tx pgx.Tx) error {
		var sess dbSession
		err := tx.QueryRow(ctx, `
			SELECT id, user_id, refresh_token_hash, expires_at, revoked_at
			FROM user_sessions
			WHERE refresh_token_hash = $1
			FOR UPDATE
		`, tokenHash).Scan(&sess.ID, &sess.UserID, &sess.RefreshTokenHash, &sess.ExpiresAt, &sess.RevokedAt)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.Unauthorized("INVALID_REFRESH_TOKEN", "Refresh token is invalid.")
			}
			return httpx.InternalError(fmt.Errorf("query refresh session: %w", err))
		}

		if sess.RevokedAt != nil {
			// Token reuse detection: revoke every active session of this user.
			if _, revErr := tx.Exec(ctx, `
				UPDATE user_sessions
				SET revoked_at = now()
				WHERE user_id = $1 AND revoked_at IS NULL
			`, sess.UserID); revErr != nil {
				return httpx.InternalError(fmt.Errorf("revoke all sessions on token reuse: %w", revErr))
			}
			return httpx.Unauthorized("REFRESH_TOKEN_REVOKED", "Refresh token has already been revoked.")
		}

		if !sess.ExpiresAt.After(now) {
			if _, revErr := tx.Exec(ctx, `
				UPDATE user_sessions SET revoked_at = now() WHERE id = $1
			`, sess.ID); revErr != nil {
				return httpx.InternalError(fmt.Errorf("expire refresh session: %w", revErr))
			}
			return httpx.Unauthorized("REFRESH_TOKEN_EXPIRED", "Refresh token has expired.")
		}

		if err := tx.QueryRow(ctx, `
			SELECT id, email, display_name, avatar_url, email_verified_at, status, created_at, updated_at
			FROM users
			WHERE id = $1
		`, sess.UserID).Scan(
			&user.ID, &user.Email, &user.DisplayName, &user.AvatarURL,
			&user.EmailVerifiedAt, &user.Status, &user.CreatedAt, &user.UpdatedAt,
		); err != nil {
			return httpx.InternalError(fmt.Errorf("load session user: %w", err))
		}
		if user.Status != UserStatusActive {
			return httpx.Unauthorized("ACCOUNT_INACTIVE", "Account is deactivated or deleted.")
		}

		if _, err := tx.Exec(ctx, `
			UPDATE user_sessions
			SET revoked_at = now(), last_used_at = now()
			WHERE id = $1
		`, sess.ID); err != nil {
			return httpx.InternalError(fmt.Errorf("rotate old session: %w", err))
		}

		if err := insertSessionTx(ctx, tx, user.ID, HashToken(newRefreshToken), newExpiresAt, meta); err != nil {
			return httpx.InternalError(err)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}

	return s.buildAuthResponse(user, newRefreshToken)
}

// Logout revokes either a single refresh session or all sessions for the authenticated user.
func (s *Service) Logout(ctx context.Context, userID uuid.UUID, rawRefreshToken string, revokeAll bool) error {
	rawRefreshToken = strings.TrimSpace(rawRefreshToken)

	if revokeAll {
		if userID == uuid.Nil {
			return httpx.Unauthorized("UNAUTHORIZED", "Authentication is required to revoke all sessions.")
		}
		if _, err := s.pool.Exec(ctx, `
			UPDATE user_sessions
			SET revoked_at = now()
			WHERE user_id = $1 AND revoked_at IS NULL
		`, userID); err != nil {
			return httpx.InternalError(fmt.Errorf("revoke all sessions: %w", err))
		}
		return nil
	}

	if rawRefreshToken != "" {
		tokenHash := HashToken(rawRefreshToken)
		if userID != uuid.Nil {
			if _, err := s.pool.Exec(ctx, `
				UPDATE user_sessions
				SET revoked_at = now()
				WHERE refresh_token_hash = $1 AND user_id = $2 AND revoked_at IS NULL
			`, tokenHash, userID); err != nil {
				return httpx.InternalError(fmt.Errorf("revoke user session: %w", err))
			}
			return nil
		}
		if _, err := s.pool.Exec(ctx, `
			UPDATE user_sessions
			SET revoked_at = now()
			WHERE refresh_token_hash = $1 AND revoked_at IS NULL
		`, tokenHash); err != nil {
			return httpx.InternalError(fmt.Errorf("revoke session by token: %w", err))
		}
		return nil
	}

	if userID == uuid.Nil {
		return httpx.Unauthorized("UNAUTHORIZED", "Provide a refresh token or valid access token to logout.")
	}
	return nil
}

// GetMe returns the authenticated user's profile.
func (s *Service) GetMe(ctx context.Context, userID uuid.UUID) (*User, error) {
	if userID == uuid.Nil {
		return nil, httpx.Unauthorized("UNAUTHORIZED", "Authentication required.")
	}
	var user dbUser
	err := s.pool.QueryRow(ctx, `
		SELECT id, email, display_name, avatar_url, email_verified_at, status, created_at, updated_at
		FROM users
		WHERE id = $1 AND status <> 'DELETED'
	`, userID).Scan(
		&user.ID, &user.Email, &user.DisplayName, &user.AvatarURL,
		&user.EmailVerifiedAt, &user.Status, &user.CreatedAt, &user.UpdatedAt,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.Unauthorized("UNAUTHORIZED", "User account no longer exists.")
		}
		return nil, httpx.InternalError(fmt.Errorf("query auth me: %w", err))
	}
	if user.Status != UserStatusActive {
		return nil, httpx.Unauthorized("ACCOUNT_INACTIVE", "Account is deactivated or deleted.")
	}
	apiUser := user.toAPI()
	return &apiUser, nil
}

// VerifyEmail consumes a single-use email verification token and marks the user's email verified.
func (s *Service) VerifyEmail(ctx context.Context, req VerifyEmailRequest) error {
	rawToken := strings.TrimSpace(req.Token)
	if len(rawToken) < 16 {
		return httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.",
			httpx.FieldError("token", "INVALID_TOKEN", "verification token is invalid"))
	}

	tokenHash := HashToken(rawToken)
	now := time.Now().UTC()

	return db.WithTx(ctx, s.pool, func(tx pgx.Tx) error {
		var rec dbTokenRecord
		err := tx.QueryRow(ctx, `
			SELECT id, user_id, expires_at, used_at
			FROM email_verification_tokens
			WHERE token_hash = $1
			FOR UPDATE
		`, tokenHash).Scan(&rec.ID, &rec.UserID, &rec.ExpiresAt, &rec.UsedAt)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.BadRequest("INVALID_VERIFICATION_TOKEN", "Email verification token is invalid.")
			}
			return httpx.InternalError(fmt.Errorf("query email verification token: %w", err))
		}
		if rec.UsedAt != nil {
			return httpx.BadRequest("VERIFICATION_TOKEN_USED", "Email verification token has already been used.")
		}
		if !rec.ExpiresAt.After(now) {
			return httpx.BadRequest("VERIFICATION_TOKEN_EXPIRED", "Email verification token has expired.")
		}

		if _, err := tx.Exec(ctx, `
			UPDATE email_verification_tokens SET used_at = now() WHERE id = $1
		`, rec.ID); err != nil {
			return httpx.InternalError(fmt.Errorf("mark verification token used: %w", err))
		}

		if _, err := tx.Exec(ctx, `
			UPDATE users SET email_verified_at = COALESCE(email_verified_at, now()) WHERE id = $1
		`, rec.UserID); err != nil {
			return httpx.InternalError(fmt.Errorf("verify user email: %w", err))
		}
		return nil
	})
}

// ForgotPassword generates a single-use password reset token if the account exists.
// It always returns nil for valid email syntax to prevent account enumeration.
func (s *Service) ForgotPassword(ctx context.Context, req ForgotPasswordRequest) error {
	email := httpx.NormalizeEmail(req.Email)
	if !httpx.ValidateEmail(email) {
		return httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.",
			httpx.FieldError("email", "INVALID_EMAIL", "must be a valid email address"))
	}

	var userID uuid.UUID
	err := s.pool.QueryRow(ctx, `
		SELECT id
		FROM users
		WHERE email = $1 AND status = 'ACTIVE'
	`, email).Scan(&userID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil
		}
		return httpx.InternalError(fmt.Errorf("lookup user for password reset: %w", err))
	}

	rawToken, err := GenerateOpaqueToken(32)
	if err != nil {
		return httpx.InternalError(err)
	}
	expiresAt := time.Now().UTC().Add(s.cfg.PasswordResetTTL)

	if _, err := s.pool.Exec(ctx, `
		INSERT INTO password_reset_tokens (user_id, token_hash, expires_at)
		VALUES ($1, $2, $3)
	`, userID, HashToken(rawToken), expiresAt); err != nil {
		return httpx.InternalError(fmt.Errorf("insert password reset token: %w", err))
	}

	_ = s.passwordResetNotifier.SendPasswordReset(ctx, userID, email, rawToken, expiresAt)
	return nil
}

// ResetPassword validates a single-use reset token, updates the password hash, and revokes all sessions.
func (s *Service) ResetPassword(ctx context.Context, req ResetPasswordRequest) error {
	rawToken := strings.TrimSpace(req.Token)
	var details []httpx.ErrorDetail
	if len(rawToken) < 16 {
		details = append(details, httpx.FieldError("token", "INVALID_TOKEN", "reset token is invalid"))
	}
	if len(req.NewPassword) < 8 || len(req.NewPassword) > 128 {
		details = append(details, httpx.FieldError("new_password", "INVALID_PASSWORD", "new_password must be between 8 and 128 characters"))
	}
	if len(details) > 0 {
		return httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}

	newHash, err := HashPassword(req.NewPassword)
	if err != nil {
		return httpx.InternalError(err)
	}
	tokenHash := HashToken(rawToken)
	now := time.Now().UTC()

	return db.WithTx(ctx, s.pool, func(tx pgx.Tx) error {
		var rec dbTokenRecord
		err := tx.QueryRow(ctx, `
			SELECT id, user_id, expires_at, used_at
			FROM password_reset_tokens
			WHERE token_hash = $1
			FOR UPDATE
		`, tokenHash).Scan(&rec.ID, &rec.UserID, &rec.ExpiresAt, &rec.UsedAt)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.BadRequest("INVALID_RESET_TOKEN", "Password reset token is invalid.")
			}
			return httpx.InternalError(fmt.Errorf("query password reset token: %w", err))
		}
		if rec.UsedAt != nil {
			return httpx.BadRequest("RESET_TOKEN_USED", "Password reset token has already been used.")
		}
		if !rec.ExpiresAt.After(now) {
			return httpx.BadRequest("RESET_TOKEN_EXPIRED", "Password reset token has expired.")
		}

		if _, err := tx.Exec(ctx, `
			UPDATE password_reset_tokens SET used_at = now() WHERE id = $1
		`, rec.ID); err != nil {
			return httpx.InternalError(fmt.Errorf("mark password reset token used: %w", err))
		}

		if _, err := tx.Exec(ctx, `
			INSERT INTO auth_identities (user_id, provider, secret_hash)
			VALUES ($1, $2, $3)
			ON CONFLICT (user_id, provider) DO UPDATE
			SET secret_hash = EXCLUDED.secret_hash
		`, rec.UserID, ProviderEmailPassword, newHash); err != nil {
			return httpx.InternalError(fmt.Errorf("upsert password identity: %w", err))
		}

		if _, err := tx.Exec(ctx, `
			UPDATE user_sessions
			SET revoked_at = now()
			WHERE user_id = $1 AND revoked_at IS NULL
		`, rec.UserID); err != nil {
			return httpx.InternalError(fmt.Errorf("revoke sessions after password reset: %w", err))
		}
		return nil
	})
}

func (s *Service) buildAuthResponse(user dbUser, rawRefreshToken string) (*AuthResponse, error) {
	accessToken, expiresIn, err := s.tokens.MintAccessToken(user.ID)
	if err != nil {
		return nil, httpx.InternalError(err)
	}
	return &AuthResponse{
		AccessToken:  accessToken,
		RefreshToken: rawRefreshToken,
		TokenType:    "Bearer",
		ExpiresIn:    expiresIn,
		User:         user.toAPI(),
	}, nil
}

func insertSessionTx(ctx context.Context, tx pgx.Tx, userID uuid.UUID, tokenHash string, expiresAt time.Time, meta SessionMetadata) error {
	_, err := tx.Exec(ctx, `
		INSERT INTO user_sessions (user_id, refresh_token_hash, device_name, ip_address, user_agent, expires_at, last_used_at)
		VALUES ($1, $2, $3, $4, $5, $6, now())
	`, userID, tokenHash, meta.DeviceName, meta.IPAddress, meta.UserAgent, expiresAt)
	if err != nil {
		return fmt.Errorf("insert user session: %w", err)
	}
	return nil
}
