package notifications

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/freshly/api/internal/db"
	"github.com/freshly/api/internal/httpx"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

type Service struct {
	pool *pgxpool.Pool
}

func NewService(pool *pgxpool.Pool) (*Service, error) {
	if pool == nil {
		return nil, errors.New("notifications service requires database pool")
	}
	return &Service{pool: pool}, nil
}

func (s *Service) List(
	ctx context.Context,
	userID uuid.UUID,
	unreadOnly bool,
	householdID *uuid.UUID,
	notificationType string,
	page httpx.PaginationParams,
) ([]Notification, int, error) {
	var householdFilter any
	if householdID != nil {
		householdFilter = *householdID
	}
	typeFilter := strings.TrimSpace(notificationType)
	var total int
	if err := s.pool.QueryRow(ctx, `
		SELECT COUNT(*)
		FROM notifications
		WHERE user_id = $1
		  AND ($2 = FALSE OR read_at IS NULL)
		  AND ($3::uuid IS NULL OR household_id = $3::uuid)
		  AND ($4 = '' OR notification_type = $4)
	`, userID, unreadOnly, householdFilter, typeFilter).Scan(&total); err != nil {
		return nil, 0, httpx.InternalError(fmt.Errorf("count notifications: %w", err))
	}

	rows, err := s.pool.Query(ctx, `
		SELECT id, user_id, household_id, notification_type, title, message,
		       reference_type, reference_id, read_at, created_at
		FROM notifications
		WHERE user_id = $1
		  AND ($2 = FALSE OR read_at IS NULL)
		  AND ($3::uuid IS NULL OR household_id = $3::uuid)
		  AND ($4 = '' OR notification_type = $4)
		ORDER BY created_at DESC
		LIMIT $5 OFFSET $6
	`, userID, unreadOnly, householdFilter, typeFilter, page.Limit, page.Offset())
	if err != nil {
		return nil, 0, httpx.InternalError(fmt.Errorf("list notifications: %w", err))
	}
	defer rows.Close()

	items := make([]Notification, 0)
	for rows.Next() {
		var item Notification
		if err := rows.Scan(
			&item.ID, &item.UserID, &item.HouseholdID, &item.NotificationType,
			&item.Title, &item.Message, &item.ReferenceType, &item.ReferenceID,
			&item.ReadAt, &item.CreatedAt,
		); err != nil {
			return nil, 0, httpx.InternalError(fmt.Errorf("scan notification: %w", err))
		}
		items = append(items, item)
	}
	if err := rows.Err(); err != nil {
		return nil, 0, httpx.InternalError(fmt.Errorf("iterate notifications: %w", err))
	}
	return items, total, nil
}

func (s *Service) MarkRead(ctx context.Context, userID, notificationID uuid.UUID) (*Notification, error) {
	var item Notification
	err := s.pool.QueryRow(ctx, `
		UPDATE notifications
		SET read_at = COALESCE(read_at, now())
		WHERE id = $1 AND user_id = $2
		RETURNING id, user_id, household_id, notification_type, title, message,
		          reference_type, reference_id, read_at, created_at
	`, notificationID, userID).Scan(
		&item.ID, &item.UserID, &item.HouseholdID, &item.NotificationType,
		&item.Title, &item.Message, &item.ReferenceType, &item.ReferenceID,
		&item.ReadAt, &item.CreatedAt,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.NotFound("NOTIFICATION_NOT_FOUND", "Notification not found.")
		}
		return nil, httpx.InternalError(fmt.Errorf("mark notification read: %w", err))
	}
	return &item, nil
}

func (s *Service) MarkAllRead(ctx context.Context, userID uuid.UUID, householdID *uuid.UUID) (*ReadAllResult, error) {
	command, err := s.pool.Exec(ctx, `
		UPDATE notifications
		SET read_at = COALESCE(read_at, now())
		WHERE user_id = $1
		  AND read_at IS NULL
		  AND ($2::uuid IS NULL OR household_id = $2::uuid)
	`, userID, householdID)
	if err != nil {
		return nil, httpx.InternalError(fmt.Errorf("mark notifications read: %w", err))
	}
	return &ReadAllResult{UpdatedCount: int(command.RowsAffected())}, nil
}

func (s *Service) GetPreferences(ctx context.Context, userID uuid.UUID) (*Preferences, error) {
	var categoriesJSON []byte
	p := Preferences{UserID: userID}
	err := s.pool.QueryRow(ctx, `
		SELECT push_enabled, in_app_enabled, categories, reminder_lead_days,
		       quiet_hours_start, quiet_hours_end, updated_at
		FROM notification_preferences
		WHERE user_id = $1
	`, userID).Scan(
		&p.PushEnabled, &p.InAppEnabled, &categoriesJSON, &p.ReminderLeadDays,
		&p.QuietHoursStart, &p.QuietHoursEnd, &p.UpdatedAt,
	)
	if err != nil {
		if !errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.InternalError(fmt.Errorf("load notification preferences: %w", err))
		}
		_, err = s.pool.Exec(ctx, `
			INSERT INTO notification_preferences (user_id)
			VALUES ($1)
			ON CONFLICT (user_id) DO NOTHING
		`, userID)
		if err != nil {
			return nil, httpx.InternalError(fmt.Errorf("initialize notification preferences: %w", err))
		}
		p.PushEnabled = true
		p.InAppEnabled = true
		p.ExpiryAttentionEnabled = true
		p.HouseholdActivityEnabled = true
		p.ScanCompletedEnabled = true
		p.ReminderLeadDays = 3
		p.UpdatedAt = time.Now().UTC()
		return &p, nil
	}

	categories := map[string]bool{}
	if len(categoriesJSON) > 0 {
		_ = json.Unmarshal(categoriesJSON, &categories)
	}
	p.ExpiryAttentionEnabled = categories["expiry_attention"] != false
	p.HouseholdActivityEnabled = categories["household_activity"] != false
	p.ScanCompletedEnabled = categories["scan_completed"] != false
	p.UpdatedAt = p.UpdatedAt.UTC()
	return &p, nil
}

func (s *Service) UpdatePreferences(ctx context.Context, userID uuid.UUID, req UpdatePreferencesRequest) (*Preferences, error) {
	if req.ReminderLeadDays != nil && (*req.ReminderLeadDays < 0 || *req.ReminderLeadDays > 30) {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "Invalid reminder lead days.",
			httpx.FieldError("reminder_lead_days", "OUT_OF_RANGE", "must be between 0 and 30"))
	}
	current, err := s.GetPreferences(ctx, userID)
	if err != nil {
		return nil, err
	}
	if req.PushEnabled != nil {
		current.PushEnabled = *req.PushEnabled
	}
	if req.InAppEnabled != nil {
		current.InAppEnabled = *req.InAppEnabled
	}
	if req.ExpiryAttentionEnabled != nil {
		current.ExpiryAttentionEnabled = *req.ExpiryAttentionEnabled
	}
	if req.HouseholdActivityEnabled != nil {
		current.HouseholdActivityEnabled = *req.HouseholdActivityEnabled
	}
	if req.ScanCompletedEnabled != nil {
		current.ScanCompletedEnabled = *req.ScanCompletedEnabled
	}
	if req.ReminderLeadDays != nil {
		current.ReminderLeadDays = *req.ReminderLeadDays
	}
	if req.QuietHoursStart != nil {
		current.QuietHoursStart = req.QuietHoursStart
	}
	if req.QuietHoursEnd != nil {
		current.QuietHoursEnd = req.QuietHoursEnd
	}
	categories, _ := json.Marshal(map[string]bool{
		"expiry_attention":   current.ExpiryAttentionEnabled,
		"household_activity": current.HouseholdActivityEnabled,
		"scan_completed":     current.ScanCompletedEnabled,
	})
	err = db.WithTx(ctx, s.pool, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, `
			UPDATE notification_preferences
			SET push_enabled = $2,
			    in_app_enabled = $3,
			    categories = $4,
			    reminder_lead_days = $5,
			    quiet_hours_start = $6::time,
			    quiet_hours_end = $7::time
			WHERE user_id = $1
		`, userID, current.PushEnabled, current.InAppEnabled, categories,
			current.ReminderLeadDays, current.QuietHoursStart, current.QuietHoursEnd)
		return err
	})
	if err != nil {
		return nil, httpx.InternalError(fmt.Errorf("update notification preferences: %w", err))
	}
	return s.GetPreferences(ctx, userID)
}
