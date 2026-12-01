package households

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/freshly/api/internal/activity"
	"github.com/freshly/api/internal/auth"
	"github.com/freshly/api/internal/config"
	"github.com/freshly/api/internal/db"
	"github.com/freshly/api/internal/httpx"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// Service implements household creation, membership, RBAC, ownership transfer, and invitations.
type Service struct {
	pool               *pgxpool.Pool
	cfg                *config.Config
	invitationNotifier InvitationNotifier
}

// NewService constructs a households Service.
func NewService(pool *pgxpool.Pool, cfg *config.Config, notifier InvitationNotifier) (*Service, error) {
	if pool == nil {
		return nil, errors.New("households service requires database pool")
	}
	if cfg == nil {
		return nil, errors.New("households service requires config")
	}
	if notifier == nil {
		notifier = NoopInvitationNotifier{}
	}
	return &Service{
		pool:               pool,
		cfg:                cfg,
		invitationNotifier: notifier,
	}, nil
}

// RequireActiveMemberTx verifies the user is an active member of householdID inside a user-scoped RLS transaction.
func RequireActiveMemberTx(ctx context.Context, tx pgx.Tx, householdID, userID uuid.UUID) (role string, householdStatus string, err error) {
	err = tx.QueryRow(ctx, `
		SELECT hm.role, h.status
		FROM households h
		JOIN household_members hm
		  ON hm.household_id = h.id
		 AND hm.user_id = $2
		 AND hm.status = 'ACTIVE'
		WHERE h.id = $1
	`, householdID, userID).Scan(&role, &householdStatus)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return "", "", httpx.NotFound("HOUSEHOLD_NOT_FOUND", "Household not found or access denied.")
		}
		return "", "", httpx.InternalError(fmt.Errorf("check household membership: %w", err))
	}
	return role, householdStatus, nil
}

// RequireActiveOwnerTx verifies the user is an active OWNER of householdID inside a user-scoped RLS transaction.
func RequireActiveOwnerTx(ctx context.Context, tx pgx.Tx, householdID, userID uuid.UUID) (householdStatus string, err error) {
	role, status, err := RequireActiveMemberTx(ctx, tx, householdID, userID)
	if err != nil {
		return "", err
	}
	if role != RoleOwner {
		return "", httpx.Forbidden("FORBIDDEN", "Owner role is required for this household action.")
	}
	return status, nil
}

// Create creates a new household, adds the creator as OWNER, seeds default storage locations, and logs activity.
func (s *Service) Create(ctx context.Context, userID uuid.UUID, req CreateHouseholdRequest) (*Household, error) {
	name := strings.TrimSpace(req.Name)
	timezone := strings.TrimSpace(req.Timezone)
	if timezone == "" {
		timezone = "UTC"
	}

	var details []httpx.ErrorDetail
	if name == "" || len(name) > 120 {
		details = append(details, httpx.FieldError("name", "INVALID_NAME", "name must be between 1 and 120 characters"))
	}
	if !httpx.ValidateTimezone(timezone) {
		details = append(details, httpx.FieldError("timezone", "INVALID_TIMEZONE", "timezone must be a valid IANA timezone"))
	}
	if len(details) > 0 {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}

	var hh Household
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if err := tx.QueryRow(ctx, `
			INSERT INTO households (name, timezone, created_by, status)
			VALUES ($1, $2, $3, 'ACTIVE')
			RETURNING id, name, timezone, created_by, status, created_at, updated_at, deleted_at
		`, name, timezone, userID).Scan(
			&hh.ID, &hh.Name, &hh.Timezone, &hh.CreatedBy, &hh.Status,
			&hh.CreatedAt, &hh.UpdatedAt, &hh.DeletedAt,
		); err != nil {
			return httpx.InternalError(fmt.Errorf("insert household: %w", err))
		}

		if _, err := tx.Exec(ctx, `
			INSERT INTO household_members (household_id, user_id, role, status, joined_at)
			VALUES ($1, $2, 'OWNER', 'ACTIVE', now())
		`, hh.ID, userID); err != nil {
			return httpx.InternalError(fmt.Errorf("insert owner membership: %w", err))
		}

		defaultLocations := []struct {
			name        string
			storageType string
		}{
			{"Refrigerator", "REFRIGERATED"},
			{"Freezer", "FROZEN"},
			{"Pantry", "PANTRY"},
		}
		for _, loc := range defaultLocations {
			if _, err := tx.Exec(ctx, `
				INSERT INTO storage_locations (household_id, name, storage_type)
				VALUES ($1, $2, $3)
			`, hh.ID, loc.name, loc.storageType); err != nil {
				return httpx.InternalError(fmt.Errorf("seed default storage location %s: %w", loc.name, err))
			}
		}

		if err := activity.RecordTx(ctx, tx, hh.ID, userID, "HOUSEHOLD_CREATED", "HOUSEHOLD", hh.ID, map[string]any{
			"name":     hh.Name,
			"timezone": hh.Timezone,
		}); err != nil {
			return httpx.InternalError(err)
		}

		return nil
	})
	if err != nil {
		return nil, err
	}

	role := RoleOwner
	hh.MyRole = &role
	hh.MemberCount = 1
	hh.CreatedAt = hh.CreatedAt.UTC()
	hh.UpdatedAt = hh.UpdatedAt.UTC()
	return &hh, nil
}

// List returns paginated households where the authenticated user is an active member.
func (s *Service) List(ctx context.Context, userID uuid.UUID, statusFilter string, page httpx.PaginationParams) ([]Household, int, error) {
	statusFilter = strings.ToUpper(strings.TrimSpace(statusFilter))
	if statusFilter != "" && statusFilter != HouseholdStatusActive && statusFilter != HouseholdStatusArchived {
		return nil, 0, httpx.BadRequest("INVALID_STATUS", "status must be ACTIVE or ARCHIVED",
			httpx.FieldError("status", "INVALID_STATUS", "must be ACTIVE or ARCHIVED"))
	}

	var total int
	items := make([]Household, 0)
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if err := tx.QueryRow(ctx, `
			SELECT COUNT(*)
			FROM households h
			JOIN household_members hm
			  ON hm.household_id = h.id
			 AND hm.user_id = $1
			 AND hm.status = 'ACTIVE'
			WHERE ($2 = '' OR h.status = $2)
		`, userID, statusFilter).Scan(&total); err != nil {
			return httpx.InternalError(fmt.Errorf("count households: %w", err))
		}

		rows, err := tx.Query(ctx, `
			SELECT h.id, h.name, h.timezone, h.created_by, h.status, hm.role,
			       (SELECT COUNT(*) FROM household_members m WHERE m.household_id = h.id AND m.status = 'ACTIVE') AS member_count,
			       h.created_at, h.updated_at, h.deleted_at
			FROM households h
			JOIN household_members hm
			  ON hm.household_id = h.id
			 AND hm.user_id = $1
			 AND hm.status = 'ACTIVE'
			WHERE ($2 = '' OR h.status = $2)
			ORDER BY h.created_at ASC
			LIMIT $3 OFFSET $4
		`, userID, statusFilter, page.Limit, page.Offset())
		if err != nil {
			return httpx.InternalError(fmt.Errorf("list households: %w", err))
		}
		defer rows.Close()

		for rows.Next() {
			var (
				hh   Household
				role string
			)
			if err := rows.Scan(
				&hh.ID, &hh.Name, &hh.Timezone, &hh.CreatedBy, &hh.Status,
				&role, &hh.MemberCount, &hh.CreatedAt, &hh.UpdatedAt, &hh.DeletedAt,
			); err != nil {
				return httpx.InternalError(fmt.Errorf("scan household: %w", err))
			}
			hh.MyRole = &role
			hh.CreatedAt = hh.CreatedAt.UTC()
			hh.UpdatedAt = hh.UpdatedAt.UTC()
			items = append(items, hh)
		}
		return rows.Err()
	})
	if err != nil {
		return nil, 0, err
	}
	return items, total, nil
}

// Get returns details for a household where the user is an active member.
func (s *Service) Get(ctx context.Context, userID, householdID uuid.UUID) (*Household, error) {
	var hh Household
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		return scanHouseholdTx(ctx, tx, householdID, userID, &hh)
	})
	if err != nil {
		return nil, err
	}
	return &hh, nil
}

// Update modifies household name and/or timezone (OWNER only, active household only).
func (s *Service) Update(ctx context.Context, userID, householdID uuid.UUID, req UpdateHouseholdRequest) (*Household, error) {
	var details []httpx.ErrorDetail
	var cleanName *string
	if req.Name != nil {
		trimmed := strings.TrimSpace(*req.Name)
		if trimmed == "" || len(trimmed) > 120 {
			details = append(details, httpx.FieldError("name", "INVALID_NAME", "name must be between 1 and 120 characters"))
		} else {
			cleanName = &trimmed
		}
	}

	var cleanTZ *string
	if req.Timezone != nil {
		trimmed := strings.TrimSpace(*req.Timezone)
		if !httpx.ValidateTimezone(trimmed) {
			details = append(details, httpx.FieldError("timezone", "INVALID_TIMEZONE", "timezone must be a valid IANA timezone"))
		} else {
			cleanTZ = &trimmed
		}
	}
	if len(details) > 0 {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}

	var hh Household
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		status, err := RequireActiveOwnerTx(ctx, tx, householdID, userID)
		if err != nil {
			return err
		}
		if status != HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Archived households cannot be modified.")
		}

		if cleanName != nil || cleanTZ != nil {
			if _, err := tx.Exec(ctx, `
				UPDATE households
				SET name     = COALESCE($2, name),
				    timezone = COALESCE($3, timezone)
				WHERE id = $1
			`, householdID, cleanName, cleanTZ); err != nil {
				return httpx.InternalError(fmt.Errorf("update household: %w", err))
			}

			if err := activity.RecordTx(ctx, tx, householdID, userID, "HOUSEHOLD_UPDATED", "HOUSEHOLD", householdID, map[string]any{
				"name":     cleanName,
				"timezone": cleanTZ,
			}); err != nil {
				return httpx.InternalError(err)
			}
		}

		return scanHouseholdTx(ctx, tx, householdID, userID, &hh)
	})
	if err != nil {
		return nil, err
	}
	return &hh, nil
}

// CreateInvitation creates a pending invitation for invited_email (OWNER only).
func (s *Service) CreateInvitation(ctx context.Context, userID, householdID uuid.UUID, req CreateInvitationRequest) (*HouseholdInvitation, error) {
	email := httpx.NormalizeEmail(req.InvitedEmail)
	role := strings.ToUpper(strings.TrimSpace(req.Role))
	if role == "" {
		role = RoleMember
	}

	var details []httpx.ErrorDetail
	if !httpx.ValidateEmail(email) {
		details = append(details, httpx.FieldError("invited_email", "INVALID_EMAIL", "must be a valid email address"))
	}
	if role != RoleOwner && role != RoleMember {
		details = append(details, httpx.FieldError("role", "INVALID_ROLE", "role must be OWNER or MEMBER"))
	}
	if len(details) > 0 {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}

	rawToken, err := auth.GenerateOpaqueToken(32)
	if err != nil {
		return nil, httpx.InternalError(err)
	}
	expiresAt := time.Now().UTC().Add(s.cfg.HouseholdInvitationTTL)

	var (
		inv           HouseholdInvitation
		householdName string
	)
	err = db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		status, err := RequireActiveOwnerTx(ctx, tx, householdID, userID)
		if err != nil {
			return err
		}
		if status != HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Cannot invite members to an archived household.")
		}

		if err := tx.QueryRow(ctx, `SELECT name FROM households WHERE id = $1`, householdID).Scan(&householdName); err != nil {
			return httpx.InternalError(fmt.Errorf("load household name: %w", err))
		}

		var alreadyMember bool
		if err := tx.QueryRow(ctx, `
			SELECT EXISTS (
				SELECT 1
				FROM household_members hm
				JOIN users u ON u.id = hm.user_id
				WHERE hm.household_id = $1
				  AND hm.status = 'ACTIVE'
				  AND u.email = $2
			)
		`, householdID, email).Scan(&alreadyMember); err != nil {
			return httpx.InternalError(fmt.Errorf("check existing household member: %w", err))
		}
		if alreadyMember {
			return httpx.Conflict("ALREADY_MEMBER", "User is already an active member of this household.")
		}

		var pendingExists bool
		if err := tx.QueryRow(ctx, `
			SELECT EXISTS (
				SELECT 1
				FROM household_invitations
				WHERE household_id = $1
				  AND invited_email = $2
				  AND status = 'PENDING'
				  AND expires_at > now()
			)
		`, householdID, email).Scan(&pendingExists); err != nil {
			return httpx.InternalError(fmt.Errorf("check pending invitation: %w", err))
		}
		if pendingExists {
			return httpx.Conflict("INVITATION_ALREADY_PENDING", "A pending invitation already exists for this email.")
		}

		if err := tx.QueryRow(ctx, `
			INSERT INTO household_invitations (household_id, invited_email, invited_by, role, invitation_token_hash, status, expires_at)
			VALUES ($1, $2, $3, $4, $5, 'PENDING', $6)
			RETURNING id, household_id, invited_email, invited_by, role, status, expires_at, accepted_at, created_at
		`, householdID, email, userID, role, auth.HashToken(rawToken), expiresAt).Scan(
			&inv.ID, &inv.HouseholdID, &inv.InvitedEmail, &inv.InvitedBy,
			&inv.Role, &inv.Status, &inv.ExpiresAt, &inv.AcceptedAt, &inv.CreatedAt,
		); err != nil {
			return httpx.InternalError(fmt.Errorf("insert household invitation: %w", err))
		}

		if err := activity.RecordTx(ctx, tx, householdID, userID, "HOUSEHOLD_INVITATION_CREATED", "HOUSEHOLD_INVITATION", inv.ID, map[string]any{
			"invited_email": email,
			"role":          role,
		}); err != nil {
			return httpx.InternalError(err)
		}

		return nil
	})
	if err != nil {
		return nil, err
	}

	inv.HouseholdName = &householdName
	inv.ExpiresAt = inv.ExpiresAt.UTC()
	inv.CreatedAt = inv.CreatedAt.UTC()

	_ = s.invitationNotifier.SendHouseholdInvitation(ctx, householdID, householdName, email, rawToken, expiresAt)
	return &inv, nil
}

// ListInvitations lists household invitations (OWNER only).
func (s *Service) ListInvitations(ctx context.Context, userID, householdID uuid.UUID, statusFilter string, page httpx.PaginationParams) ([]HouseholdInvitation, int, error) {
	statusFilter = strings.ToUpper(strings.TrimSpace(statusFilter))
	if statusFilter != "" {
		switch statusFilter {
		case InvitationStatusPending, InvitationStatusAccepted, InvitationStatusRejected, InvitationStatusRevoked, InvitationStatusExpired:
		default:
			return nil, 0, httpx.BadRequest("INVALID_STATUS", "invalid invitation status filter",
				httpx.FieldError("status", "INVALID_STATUS", "invalid invitation status"))
		}
	}

	var total int
	items := make([]HouseholdInvitation, 0)
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if _, err := RequireActiveOwnerTx(ctx, tx, householdID, userID); err != nil {
			return err
		}

		if err := tx.QueryRow(ctx, `
			SELECT COUNT(*)
			FROM household_invitations
			WHERE household_id = $1 AND ($2 = '' OR status = $2)
		`, householdID, statusFilter).Scan(&total); err != nil {
			return httpx.InternalError(fmt.Errorf("count invitations: %w", err))
		}

		rows, err := tx.Query(ctx, `
			SELECT hi.id, hi.household_id, h.name, hi.invited_email, hi.invited_by, hi.role, hi.status,
			       hi.expires_at, hi.accepted_at, hi.created_at
			FROM household_invitations hi
			JOIN households h ON h.id = hi.household_id
			WHERE hi.household_id = $1 AND ($2 = '' OR hi.status = $2)
			ORDER BY hi.created_at DESC
			LIMIT $3 OFFSET $4
		`, householdID, statusFilter, page.Limit, page.Offset())
		if err != nil {
			return httpx.InternalError(fmt.Errorf("list invitations: %w", err))
		}
		defer rows.Close()

		for rows.Next() {
			var inv HouseholdInvitation
			if err := rows.Scan(
				&inv.ID, &inv.HouseholdID, &inv.HouseholdName, &inv.InvitedEmail, &inv.InvitedBy,
				&inv.Role, &inv.Status, &inv.ExpiresAt, &inv.AcceptedAt, &inv.CreatedAt,
			); err != nil {
				return httpx.InternalError(fmt.Errorf("scan invitation: %w", err))
			}
			inv.ExpiresAt = inv.ExpiresAt.UTC()
			inv.CreatedAt = inv.CreatedAt.UTC()
			items = append(items, inv)
		}
		return rows.Err()
	})
	if err != nil {
		return nil, 0, err
	}
	return items, total, nil
}

// RevokeInvitation revokes a pending invitation (OWNER only).
func (s *Service) RevokeInvitation(ctx context.Context, userID, householdID, invitationID uuid.UUID) error {
	return db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if _, err := RequireActiveOwnerTx(ctx, tx, householdID, userID); err != nil {
			return err
		}

		var status string
		err := tx.QueryRow(ctx, `
			SELECT status
			FROM household_invitations
			WHERE id = $1 AND household_id = $2
			FOR UPDATE
		`, invitationID, householdID).Scan(&status)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("INVITATION_NOT_FOUND", "Invitation not found.")
			}
			return httpx.InternalError(fmt.Errorf("lock invitation: %w", err))
		}
		if status != InvitationStatusPending {
			return httpx.Conflict("INVITATION_NOT_PENDING", "Only pending invitations can be revoked.")
		}

		if _, err := tx.Exec(ctx, `
			UPDATE household_invitations SET status = 'REVOKED' WHERE id = $1
		`, invitationID); err != nil {
			return httpx.InternalError(fmt.Errorf("revoke invitation: %w", err))
		}

		if err := activity.RecordTx(ctx, tx, householdID, userID, "HOUSEHOLD_INVITATION_REVOKED", "HOUSEHOLD_INVITATION", invitationID, nil); err != nil {
			return httpx.InternalError(err)
		}
		return nil
	})
}

// AcceptInvitation accepts an invitation matching the authenticated user's email.
func (s *Service) AcceptInvitation(ctx context.Context, userID uuid.UUID, rawToken string) (*HouseholdMember, error) {
	rawToken = strings.TrimSpace(rawToken)
	if len(rawToken) < 16 {
		return nil, httpx.NotFound("INVITATION_NOT_FOUND", "Invitation not found.")
	}

	tokenHash := auth.HashToken(rawToken)
	now := time.Now().UTC()

	var member HouseholdMember
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var (
			invID           uuid.UUID
			householdID     uuid.UUID
			invitedEmail    string
			role            string
			status          string
			expiresAt       time.Time
			userEmail       string
			userDisplayName string
			userAvatarURL   *string
		)
		if err := tx.QueryRow(ctx, `
			SELECT email, display_name, avatar_url
			FROM users
			WHERE id = $1 AND status = 'ACTIVE'
		`, userID).Scan(&userEmail, &userDisplayName, &userAvatarURL); err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.Unauthorized("UNAUTHORIZED", "Active user account required.")
			}
			return httpx.InternalError(fmt.Errorf("load inviting user: %w", err))
		}

		err := tx.QueryRow(ctx, `
			SELECT id, household_id, invited_email, role, status, expires_at
			FROM household_invitations
			WHERE invitation_token_hash = $1
			FOR UPDATE
		`, tokenHash).Scan(&invID, &householdID, &invitedEmail, &role, &status, &expiresAt)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("INVITATION_NOT_FOUND", "Invitation not found or not intended for this account.")
			}
			return httpx.InternalError(fmt.Errorf("query invitation by token: %w", err))
		}

		if userEmail != invitedEmail {
			return httpx.Forbidden("INVITATION_EMAIL_MISMATCH", "This invitation was issued to a different email address.")
		}
		if status != InvitationStatusPending {
			return httpx.Conflict("INVITATION_ALREADY_PROCESSED", "This invitation has already been processed.")
		}
		if !expiresAt.After(now) {
			_, _ = tx.Exec(ctx, `UPDATE household_invitations SET status = 'EXPIRED' WHERE id = $1`, invID)
			return httpx.Conflict("INVITATION_EXPIRED", "This invitation has expired.")
		}

		if _, err := tx.Exec(ctx, `
			UPDATE household_invitations
			SET status = 'ACCEPTED', accepted_at = now(), accepted_by = $2
			WHERE id = $1
		`, invID, userID); err != nil {
			return httpx.InternalError(fmt.Errorf("accept invitation: %w", err))
		}

		if err := tx.QueryRow(ctx, `
			INSERT INTO household_members (household_id, user_id, role, status, joined_at)
			VALUES ($1, $2, $3, 'ACTIVE', now())
			ON CONFLICT (household_id, user_id) DO UPDATE
			SET role = EXCLUDED.role,
			    status = 'ACTIVE',
			    joined_at = COALESCE(household_members.joined_at, now())
			RETURNING id, household_id, user_id, role, status, joined_at, created_at, updated_at
		`, householdID, userID, role).Scan(
			&member.ID, &member.HouseholdID, &member.UserID, &member.Role,
			&member.MembershipStatus, &member.JoinedAt, &member.CreatedAt, &member.UpdatedAt,
		); err != nil {
			return httpx.InternalError(fmt.Errorf("activate membership from invitation: %w", err))
		}

		var householdStatus string
		if err := tx.QueryRow(ctx, `SELECT status FROM households WHERE id = $1`, householdID).Scan(&householdStatus); err != nil {
			return httpx.InternalError(fmt.Errorf("verify household status: %w", err))
		}
		if householdStatus != HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Cannot join an archived household.")
		}

		member.DisplayName = userDisplayName
		member.Email = userEmail
		member.AvatarURL = userAvatarURL
		member.JoinedAt = member.JoinedAt.UTC()
		member.CreatedAt = member.CreatedAt.UTC()
		member.UpdatedAt = member.UpdatedAt.UTC()

		if err := activity.RecordTx(ctx, tx, householdID, userID, "HOUSEHOLD_MEMBER_JOINED", "HOUSEHOLD_MEMBER", member.ID, map[string]any{
			"role": role,
		}); err != nil {
			return httpx.InternalError(err)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return &member, nil
}

// RejectInvitation rejects a pending invitation addressed to the authenticated user's email.
func (s *Service) RejectInvitation(ctx context.Context, userID uuid.UUID, rawToken string) (*HouseholdInvitation, error) {
	rawToken = strings.TrimSpace(rawToken)
	if len(rawToken) < 16 {
		return nil, httpx.NotFound("INVITATION_NOT_FOUND", "Invitation not found.")
	}
	tokenHash := auth.HashToken(rawToken)
	now := time.Now().UTC()

	var inv HouseholdInvitation
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var userEmail string
		if err := tx.QueryRow(ctx, `SELECT email FROM users WHERE id = $1 AND status = 'ACTIVE'`, userID).Scan(&userEmail); err != nil {
			return httpx.Unauthorized("UNAUTHORIZED", "Active user account required.")
		}

		err := tx.QueryRow(ctx, `
			SELECT id, household_id, invited_email, invited_by, role, status, expires_at, accepted_at, created_at
			FROM household_invitations
			WHERE invitation_token_hash = $1
			FOR UPDATE
		`, tokenHash).Scan(
			&inv.ID, &inv.HouseholdID, &inv.InvitedEmail, &inv.InvitedBy,
			&inv.Role, &inv.Status, &inv.ExpiresAt, &inv.AcceptedAt, &inv.CreatedAt,
		)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("INVITATION_NOT_FOUND", "Invitation not found or not intended for this account.")
			}
			return httpx.InternalError(fmt.Errorf("query invitation for reject: %w", err))
		}
		if inv.InvitedEmail != userEmail {
			return httpx.Forbidden("INVITATION_EMAIL_MISMATCH", "This invitation was issued to a different email address.")
		}
		if inv.Status != InvitationStatusPending {
			return httpx.Conflict("INVITATION_ALREADY_PROCESSED", "This invitation has already been processed.")
		}
		if !inv.ExpiresAt.After(now) {
			_, _ = tx.Exec(ctx, `UPDATE household_invitations SET status = 'EXPIRED' WHERE id = $1`, inv.ID)
			return httpx.Conflict("INVITATION_EXPIRED", "This invitation has expired.")
		}

		if err := tx.QueryRow(ctx, `
			UPDATE household_invitations
			SET status = 'REJECTED'
			WHERE id = $1
			RETURNING status
		`, inv.ID).Scan(&inv.Status); err != nil {
			return httpx.InternalError(fmt.Errorf("reject invitation: %w", err))
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	inv.ExpiresAt = inv.ExpiresAt.UTC()
	inv.CreatedAt = inv.CreatedAt.UTC()
	return &inv, nil
}

// ListMembers lists paginated members of a household (any active member).
func (s *Service) ListMembers(ctx context.Context, userID, householdID uuid.UUID, statusFilter string, page httpx.PaginationParams) ([]HouseholdMember, int, error) {
	statusFilter = strings.ToUpper(strings.TrimSpace(statusFilter))
	if statusFilter != "" {
		switch statusFilter {
		case MembershipStatusActive, MembershipStatusRemoved, MembershipStatusLeft:
		default:
			return nil, 0, httpx.BadRequest("INVALID_STATUS", "status must be ACTIVE, REMOVED, or LEFT",
				httpx.FieldError("status", "INVALID_STATUS", "invalid membership status"))
		}
	}

	var total int
	members := make([]HouseholdMember, 0)
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		if _, _, err := RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}

		if err := tx.QueryRow(ctx, `
			SELECT COUNT(*)
			FROM household_members
			WHERE household_id = $1 AND ($2 = '' OR status = $2)
		`, householdID, statusFilter).Scan(&total); err != nil {
			return httpx.InternalError(fmt.Errorf("count household members: %w", err))
		}

		rows, err := tx.Query(ctx, `
			SELECT hm.id, hm.household_id, hm.user_id, u.display_name, u.email, u.avatar_url,
			       hm.role, hm.status, COALESCE(hm.joined_at, hm.created_at), hm.created_at, hm.updated_at
			FROM household_members hm
			JOIN users u ON u.id = hm.user_id
			WHERE hm.household_id = $1 AND ($2 = '' OR hm.status = $2)
			ORDER BY CASE WHEN hm.role = 'OWNER' THEN 0 ELSE 1 END, hm.created_at ASC
			LIMIT $3 OFFSET $4
		`, householdID, statusFilter, page.Limit, page.Offset())
		if err != nil {
			return httpx.InternalError(fmt.Errorf("list household members: %w", err))
		}
		defer rows.Close()

		for rows.Next() {
			var m HouseholdMember
			if err := rows.Scan(
				&m.ID, &m.HouseholdID, &m.UserID, &m.DisplayName, &m.Email, &m.AvatarURL,
				&m.Role, &m.MembershipStatus, &m.JoinedAt, &m.CreatedAt, &m.UpdatedAt,
			); err != nil {
				return httpx.InternalError(fmt.Errorf("scan household member: %w", err))
			}
			m.JoinedAt = m.JoinedAt.UTC()
			m.CreatedAt = m.CreatedAt.UTC()
			m.UpdatedAt = m.UpdatedAt.UTC()
			members = append(members, m)
		}
		return rows.Err()
	})
	if err != nil {
		return nil, 0, err
	}
	return members, total, nil
}

// UpdateMemberRole updates a member's role (OWNER only), protecting against demoting the sole active OWNER.
func (s *Service) UpdateMemberRole(ctx context.Context, actorUserID, householdID, targetUserID uuid.UUID, req UpdateMemberRoleRequest) (*HouseholdMember, error) {
	role := strings.ToUpper(strings.TrimSpace(req.Role))
	if role != RoleOwner && role != RoleMember {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.",
			httpx.FieldError("role", "INVALID_ROLE", "role must be OWNER or MEMBER"))
	}

	var member HouseholdMember
	err := db.WithUserTx(ctx, s.pool, actorUserID, func(tx pgx.Tx) error {
		hhStatus, err := RequireActiveOwnerTx(ctx, tx, householdID, actorUserID)
		if err != nil {
			return err
		}
		if hhStatus != HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Cannot modify members of an archived household.")
		}

		var currentRole, currentStatus string
		err = tx.QueryRow(ctx, `
			SELECT role, status
			FROM household_members
			WHERE household_id = $1 AND user_id = $2
			FOR UPDATE
		`, householdID, targetUserID).Scan(&currentRole, &currentStatus)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("MEMBER_NOT_FOUND", "Household member not found.")
			}
			return httpx.InternalError(fmt.Errorf("lock household member: %w", err))
		}
		if currentStatus != MembershipStatusActive {
			return httpx.Conflict("MEMBER_NOT_ACTIVE", "Only active members can have their role updated.")
		}

		if currentRole == RoleOwner && role == RoleMember {
			ownerCount, err := countActiveOwnersTx(ctx, tx, householdID)
			if err != nil {
				return err
			}
			if ownerCount <= 1 {
				return httpx.Conflict("LAST_OWNER_PROTECTED", "Cannot demote the last active owner of the household.")
			}
		}

		if err := tx.QueryRow(ctx, `
			UPDATE household_members
			SET role = $3
			WHERE household_id = $1 AND user_id = $2
			RETURNING id, household_id, user_id, role, status, COALESCE(joined_at, created_at), created_at, updated_at
		`, householdID, targetUserID, role).Scan(
			&member.ID, &member.HouseholdID, &member.UserID, &member.Role,
			&member.MembershipStatus, &member.JoinedAt, &member.CreatedAt, &member.UpdatedAt,
		); err != nil {
			return httpx.InternalError(fmt.Errorf("update member role: %w", err))
		}

		if err := tx.QueryRow(ctx, `
			SELECT display_name, email, avatar_url FROM users WHERE id = $1
		`, targetUserID).Scan(&member.DisplayName, &member.Email, &member.AvatarURL); err != nil {
			return httpx.InternalError(fmt.Errorf("load updated member user: %w", err))
		}

		if err := activity.RecordTx(ctx, tx, householdID, actorUserID, "HOUSEHOLD_MEMBER_ROLE_UPDATED", "HOUSEHOLD_MEMBER", member.ID, map[string]any{
			"target_user_id": targetUserID.String(),
			"role":           role,
		}); err != nil {
			return httpx.InternalError(err)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	member.JoinedAt = member.JoinedAt.UTC()
	member.CreatedAt = member.CreatedAt.UTC()
	member.UpdatedAt = member.UpdatedAt.UTC()
	return &member, nil
}

// RemoveMember removes another member (OWNER only) or allows a member to leave (when not the sole OWNER).
func (s *Service) RemoveMember(ctx context.Context, actorUserID, householdID, targetUserID uuid.UUID) error {
	return db.WithUserTx(ctx, s.pool, actorUserID, func(tx pgx.Tx) error {
		actorRole, hhStatus, err := RequireActiveMemberTx(ctx, tx, householdID, actorUserID)
		if err != nil {
			return err
		}
		if hhStatus != HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Cannot remove members from an archived household.")
		}

		isSelf := actorUserID == targetUserID
		if !isSelf && actorRole != RoleOwner {
			return httpx.Forbidden("FORBIDDEN", "Owner role is required to remove another member.")
		}

		var targetID uuid.UUID
		var targetRole, targetStatus string
		err = tx.QueryRow(ctx, `
			SELECT id, role, status
			FROM household_members
			WHERE household_id = $1 AND user_id = $2
			FOR UPDATE
		`, householdID, targetUserID).Scan(&targetID, &targetRole, &targetStatus)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("MEMBER_NOT_FOUND", "Household member not found.")
			}
			return httpx.InternalError(fmt.Errorf("lock member for removal: %w", err))
		}
		if targetStatus != MembershipStatusActive {
			return httpx.Conflict("MEMBER_NOT_ACTIVE", "Member is no longer active in this household.")
		}

		if targetRole == RoleOwner {
			ownerCount, err := countActiveOwnersTx(ctx, tx, householdID)
			if err != nil {
				return err
			}
			if ownerCount <= 1 {
				return httpx.Conflict("LAST_OWNER_PROTECTED", "Transfer ownership before removing the last active owner.")
			}
		}

		newStatus := MembershipStatusRemoved
		activityType := "HOUSEHOLD_MEMBER_REMOVED"
		if isSelf {
			newStatus = MembershipStatusLeft
			activityType = "HOUSEHOLD_MEMBER_LEFT"
		}

		if _, err := tx.Exec(ctx, `
			UPDATE household_members
			SET status = $3
			WHERE household_id = $1 AND user_id = $2
		`, householdID, targetUserID, newStatus); err != nil {
			return httpx.InternalError(fmt.Errorf("remove household member: %w", err))
		}

		if err := activity.RecordTx(ctx, tx, householdID, actorUserID, activityType, "HOUSEHOLD_MEMBER", targetID, map[string]any{
			"target_user_id": targetUserID.String(),
		}); err != nil {
			return httpx.InternalError(err)
		}
		return nil
	})
}

// TransferOwnership atomically transfers OWNER role to another active member and demotes the actor to MEMBER.
func (s *Service) TransferOwnership(ctx context.Context, actorUserID, householdID uuid.UUID, req TransferOwnershipRequest) (*Household, error) {
	if req.NewOwnerUserID == uuid.Nil {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.",
			httpx.FieldError("new_owner_user_id", "INVALID_UUID", "new_owner_user_id must be a valid UUID"))
	}
	if req.NewOwnerUserID == actorUserID {
		return nil, httpx.BadRequest("INVALID_TRANSFER_TARGET", "You are already an owner of this household.")
	}

	var hh Household
	err := db.WithUserTx(ctx, s.pool, actorUserID, func(tx pgx.Tx) error {
		hhStatus, err := RequireActiveOwnerTx(ctx, tx, householdID, actorUserID)
		if err != nil {
			return err
		}
		if hhStatus != HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Cannot transfer ownership of an archived household.")
		}

		var targetStatus string
		err = tx.QueryRow(ctx, `
			SELECT status
			FROM household_members
			WHERE household_id = $1 AND user_id = $2
			FOR UPDATE
		`, householdID, req.NewOwnerUserID).Scan(&targetStatus)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("MEMBER_NOT_FOUND", "Target user is not a member of this household.")
			}
			return httpx.InternalError(fmt.Errorf("lock new owner membership: %w", err))
		}
		if targetStatus != MembershipStatusActive {
			return httpx.Conflict("MEMBER_NOT_ACTIVE", "Target user must be an active member of this household.")
		}

		if _, err := tx.Exec(ctx, `
			UPDATE household_members
			SET role = 'OWNER'
			WHERE household_id = $1 AND user_id = $2
		`, householdID, req.NewOwnerUserID); err != nil {
			return httpx.InternalError(fmt.Errorf("promote new owner: %w", err))
		}

		if _, err := tx.Exec(ctx, `
			UPDATE household_members
			SET role = 'MEMBER'
			WHERE household_id = $1 AND user_id = $2
		`, householdID, actorUserID); err != nil {
			return httpx.InternalError(fmt.Errorf("demote previous owner: %w", err))
		}

		if err := activity.RecordTx(ctx, tx, householdID, actorUserID, "HOUSEHOLD_OWNERSHIP_TRANSFERRED", "HOUSEHOLD", householdID, map[string]any{
			"previous_owner_user_id": actorUserID.String(),
			"new_owner_user_id":      req.NewOwnerUserID.String(),
		}); err != nil {
			return httpx.InternalError(err)
		}

		return scanHouseholdTx(ctx, tx, householdID, actorUserID, &hh)
	})
	if err != nil {
		return nil, err
	}
	return &hh, nil
}

// Archive archives a household (OWNER only), preserving all historical inventory & ledger records.
func (s *Service) Archive(ctx context.Context, actorUserID, householdID uuid.UUID) (*Household, error) {
	var hh Household
	err := db.WithUserTx(ctx, s.pool, actorUserID, func(tx pgx.Tx) error {
		hhStatus, err := RequireActiveOwnerTx(ctx, tx, householdID, actorUserID)
		if err != nil {
			return err
		}
		if hhStatus == HouseholdStatusArchived {
			return httpx.Conflict("ALREADY_ARCHIVED", "Household is already archived.")
		}

		if _, err := tx.Exec(ctx, `
			UPDATE households
			SET status = 'ARCHIVED', deleted_at = now()
			WHERE id = $1
		`, householdID); err != nil {
			return httpx.InternalError(fmt.Errorf("archive household: %w", err))
		}

		if err := activity.RecordTx(ctx, tx, householdID, actorUserID, "HOUSEHOLD_ARCHIVED", "HOUSEHOLD", householdID, nil); err != nil {
			return httpx.InternalError(err)
		}

		return scanHouseholdTx(ctx, tx, householdID, actorUserID, &hh)
	})
	if err != nil {
		return nil, err
	}
	return &hh, nil
}

func scanHouseholdTx(ctx context.Context, tx pgx.Tx, householdID, userID uuid.UUID, dst *Household) error {
	var role string
	err := tx.QueryRow(ctx, `
		SELECT h.id, h.name, h.timezone, h.created_by, h.status, hm.role,
		       (SELECT COUNT(*) FROM household_members m WHERE m.household_id = h.id AND m.status = 'ACTIVE') AS member_count,
		       h.created_at, h.updated_at, h.deleted_at
		FROM households h
		JOIN household_members hm
		  ON hm.household_id = h.id
		 AND hm.user_id = $2
		 AND hm.status = 'ACTIVE'
		WHERE h.id = $1
	`, householdID, userID).Scan(
		&dst.ID, &dst.Name, &dst.Timezone, &dst.CreatedBy, &dst.Status,
		&role, &dst.MemberCount, &dst.CreatedAt, &dst.UpdatedAt, &dst.DeletedAt,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return httpx.NotFound("HOUSEHOLD_NOT_FOUND", "Household not found or access denied.")
		}
		return httpx.InternalError(fmt.Errorf("load household: %w", err))
	}
	dst.MyRole = &role
	dst.CreatedAt = dst.CreatedAt.UTC()
	dst.UpdatedAt = dst.UpdatedAt.UTC()
	return nil
}

func countActiveOwnersTx(ctx context.Context, tx pgx.Tx, householdID uuid.UUID) (int, error) {
	var count int
	if err := tx.QueryRow(ctx, `
		SELECT COUNT(*)
		FROM household_members
		WHERE household_id = $1 AND status = 'ACTIVE' AND role = 'OWNER'
	`, householdID).Scan(&count); err != nil {
		return 0, httpx.InternalError(fmt.Errorf("count active owners: %w", err))
	}
	return count, nil
}
