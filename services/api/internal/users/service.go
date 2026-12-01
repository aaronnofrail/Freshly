package users

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/freshly/api/internal/auth"
	"github.com/freshly/api/internal/db"
	"github.com/freshly/api/internal/httpx"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// Service implements user profile management and account deactivation/anonymization.
type Service struct {
	pool *pgxpool.Pool
}

// NewService constructs a users Service.
func NewService(pool *pgxpool.Pool) (*Service, error) {
	if pool == nil {
		return nil, errors.New("users service requires database pool")
	}
	return &Service{pool: pool}, nil
}

// GetMe returns the authenticated user's profile.
func (s *Service) GetMe(ctx context.Context, userID uuid.UUID) (*auth.User, error) {
	if userID == uuid.Nil {
		return nil, httpx.Unauthorized("UNAUTHORIZED", "Authentication required.")
	}

	var (
		u               auth.User
		emailVerifiedAt *time.Time
	)
	err := s.pool.QueryRow(ctx, `
		SELECT id, email, display_name, avatar_url, email_verified_at, status, created_at, updated_at
		FROM users
		WHERE id = $1 AND status <> 'DELETED'
	`, userID).Scan(
		&u.ID, &u.Email, &u.DisplayName, &u.AvatarURL,
		&emailVerifiedAt, &u.Status, &u.CreatedAt, &u.UpdatedAt,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.NotFound("USER_NOT_FOUND", "User account not found.")
		}
		return nil, httpx.InternalError(fmt.Errorf("query user profile: %w", err))
	}
	u.EmailVerified = emailVerifiedAt != nil
	u.CreatedAt = u.CreatedAt.UTC()
	u.UpdatedAt = u.UpdatedAt.UTC()
	return &u, nil
}

// UpdateMe updates the authenticated user's display name and/or avatar URL.
func (s *Service) UpdateMe(ctx context.Context, userID uuid.UUID, req UpdateProfileRequest) (*auth.User, error) {
	if userID == uuid.Nil {
		return nil, httpx.Unauthorized("UNAUTHORIZED", "Authentication required.")
	}

	var details []httpx.ErrorDetail
	var cleanName *string
	if req.DisplayName != nil {
		trimmed := strings.TrimSpace(*req.DisplayName)
		if trimmed == "" || len(trimmed) > 120 {
			details = append(details, httpx.FieldError("display_name", "INVALID_DISPLAY_NAME", "display_name must be between 1 and 120 characters"))
		} else {
			cleanName = &trimmed
		}
	}

	var updateAvatar bool
	var cleanAvatar *string
	if req.AvatarURL.Set {
		updateAvatar = true
		if req.AvatarURL.Value != nil {
			trimmed := strings.TrimSpace(*req.AvatarURL.Value)
			if trimmed == "" {
				cleanAvatar = nil
			} else if !httpx.ValidateHTTPURL(trimmed) {
				details = append(details, httpx.FieldError("avatar_url", "INVALID_AVATAR_URL", "avatar_url must be a valid http or https URL"))
			} else {
				cleanAvatar = &trimmed
			}
		}
	}

	if len(details) > 0 {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}
	if cleanName == nil && !updateAvatar {
		return s.GetMe(ctx, userID)
	}

	var (
		u               auth.User
		emailVerifiedAt *time.Time
	)
	err := s.pool.QueryRow(ctx, `
		UPDATE users
		SET display_name = COALESCE($2, display_name),
		    avatar_url   = CASE WHEN $3 THEN $4 ELSE avatar_url END
		WHERE id = $1 AND status = 'ACTIVE'
		RETURNING id, email, display_name, avatar_url, email_verified_at, status, created_at, updated_at
	`, userID, cleanName, updateAvatar, cleanAvatar).Scan(
		&u.ID, &u.Email, &u.DisplayName, &u.AvatarURL,
		&emailVerifiedAt, &u.Status, &u.CreatedAt, &u.UpdatedAt,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.NotFound("USER_NOT_FOUND", "Active user account not found.")
		}
		return nil, httpx.InternalError(fmt.Errorf("update user profile: %w", err))
	}

	u.EmailVerified = emailVerifiedAt != nil
	u.CreatedAt = u.CreatedAt.UTC()
	u.UpdatedAt = u.UpdatedAt.UTC()
	return &u, nil
}

// DeleteMe deactivates and anonymizes the user account while preserving historical ledger integrity.
func (s *Service) DeleteMe(ctx context.Context, userID uuid.UUID, req DeleteAccountRequest) error {
	if userID == uuid.Nil {
		return httpx.Unauthorized("UNAUTHORIZED", "Authentication required.")
	}
	if len(req.Reason) > 500 {
		return httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.",
			httpx.FieldError("reason", "INVALID_REASON", "reason must be at most 500 characters"))
	}

	return db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var status string
		err := tx.QueryRow(ctx, `
			SELECT status FROM users WHERE id = $1 FOR UPDATE
		`, userID).Scan(&status)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("USER_NOT_FOUND", "User account not found.")
			}
			return httpx.InternalError(fmt.Errorf("lock user for deletion: %w", err))
		}
		if status == auth.UserStatusDeleted {
			return nil
		}

		// If the user provided a password and has a password identity, verify it.
		if req.Password != "" {
			var secretHash *string
			err := tx.QueryRow(ctx, `
				SELECT secret_hash
				FROM auth_identities
				WHERE user_id = $1 AND provider = $2
			`, userID, auth.ProviderEmailPassword).Scan(&secretHash)
			if err == nil && secretHash != nil {
				ok, verErr := auth.VerifyPassword(req.Password, *secretHash)
				if verErr != nil || !ok {
					return httpx.Unauthorized("INVALID_CREDENTIALS", "Password confirmation failed.")
				}
			}
		}

		// Prevent deletion if the user is the sole active OWNER of an active household that has other active members.
		var blockingHouseholds int
		err = tx.QueryRow(ctx, `
			SELECT COUNT(*)
			FROM household_members my_m
			JOIN households h ON h.id = my_m.household_id
			WHERE my_m.user_id = $1
			  AND my_m.status = 'ACTIVE'
			  AND my_m.role = 'OWNER'
			  AND h.status = 'ACTIVE'
			  AND EXISTS (
			      SELECT 1 FROM household_members other_m
			      WHERE other_m.household_id = h.id
			        AND other_m.status = 'ACTIVE'
			        AND other_m.user_id <> $1
			  )
			  AND NOT EXISTS (
			      SELECT 1 FROM household_members other_owner
			      WHERE other_owner.household_id = h.id
			        AND other_owner.status = 'ACTIVE'
			        AND other_owner.role = 'OWNER'
			        AND other_owner.user_id <> $1
			  )
		`, userID).Scan(&blockingHouseholds)
		if err != nil {
			return httpx.InternalError(fmt.Errorf("check sole owner households: %w", err))
		}
		if blockingHouseholds > 0 {
			return httpx.Conflict("SOLE_OWNER_CONFLICT", "Transfer ownership or archive active households with other members before deleting your account.")
		}

		if _, err := tx.Exec(ctx, `
			UPDATE household_members
			SET status = 'LEFT'
			WHERE user_id = $1 AND status = 'ACTIVE'
		`, userID); err != nil {
			return httpx.InternalError(fmt.Errorf("mark memberships left: %w", err))
		}

		if _, err := tx.Exec(ctx, `
			UPDATE user_sessions
			SET revoked_at = now()
			WHERE user_id = $1 AND revoked_at IS NULL
		`, userID); err != nil {
			return httpx.InternalError(fmt.Errorf("revoke sessions on delete: %w", err))
		}

		if _, err := tx.Exec(ctx, `
			DELETE FROM auth_identities WHERE user_id = $1
		`, userID); err != nil {
			return httpx.InternalError(fmt.Errorf("delete auth identities: %w", err))
		}

		anonymizedEmail := fmt.Sprintf("deleted+%s@deleted.freshly.local", userID.String())
		if _, err := tx.Exec(ctx, `
			UPDATE users
			SET email = $2,
			    display_name = 'Deleted User',
			    avatar_url = NULL,
			    status = 'DELETED',
			    deleted_at = now()
			WHERE id = $1
		`, userID, anonymizedEmail); err != nil {
			return httpx.InternalError(fmt.Errorf("anonymize deleted user: %w", err))
		}

		return nil
	})
}
