package sync

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/freshly/api/internal/db"
	"github.com/freshly/api/internal/households"
	"github.com/freshly/api/internal/httpx"
	"github.com/freshly/api/internal/inventory"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

type Service struct {
	pool *pgxpool.Pool
}

func NewService(pool *pgxpool.Pool) (*Service, error) {
	if pool == nil {
		return nil, errors.New("sync service requires database pool")
	}
	return &Service{pool: pool}, nil
}

func (s *Service) RegisterDevice(ctx context.Context, userID uuid.UUID, identifier, platform string) (*Device, error) {
	identifier = strings.TrimSpace(identifier)
	platform = strings.ToUpper(strings.TrimSpace(platform))
	if len(identifier) < 4 || len(identifier) > 200 {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "Invalid device identifier.",
			httpx.FieldError("device_identifier", "INVALID_IDENTIFIER", "must be 4 to 200 characters"))
	}
	if platform != "ANDROID" && platform != "IOS" && platform != "WEB" {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "Invalid device platform.",
			httpx.FieldError("platform", "INVALID_PLATFORM", "must be ANDROID, IOS, or WEB"))
	}

	var device Device
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			INSERT INTO sync_devices (user_id, device_identifier, platform)
			VALUES ($1,$2,$3)
			ON CONFLICT (user_id, device_identifier)
			DO UPDATE SET platform = EXCLUDED.platform,
			              revoked_at = NULL,
			              updated_at = now()
			RETURNING id, user_id, device_identifier, platform,
			          last_synced_at, created_at, revoked_at
		`, userID, identifier, platform).Scan(
			&device.ID, &device.UserID, &device.DeviceIdentifier, &device.Platform,
			&device.LastSyncedAt, &device.CreatedAt, &device.RevokedAt,
		)
	})
	if err != nil {
		return nil, httpx.InternalError(fmt.Errorf("register sync device: %w", err))
	}
	return &device, nil
}

func (s *Service) Submit(ctx context.Context, userID, deviceID uuid.UUID, operations []OperationInput) (*BatchResult, error) {
	var deviceUserID uuid.UUID
	if err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			SELECT user_id FROM sync_devices
			WHERE id = $1 AND revoked_at IS NULL
		`, deviceID).Scan(&deviceUserID)
	}); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.NotFound("SYNC_DEVICE_NOT_FOUND", "Sync device not found.")
		}
		return nil, httpx.InternalError(fmt.Errorf("load sync device: %w", err))
	}
	if deviceUserID != userID {
		return nil, httpx.Forbidden("FORBIDDEN", "Sync device does not belong to the authenticated user.")
	}

	results := make([]OperationResult, 0, len(operations))
	for _, operation := range operations {
		result := OperationResult{
			IdempotencyKey: operation.IdempotencyKey,
			Status:         "PENDING",
			EntityID:       operation.EntityID,
		}
		if len(operation.IdempotencyKey) < 8 || len(operation.IdempotencyKey) > 128 {
			code := "INVALID_IDEMPOTENCY_KEY"
			message := "Idempotency key must be 8 to 128 characters."
			result.Status = "FAILED"
			result.ErrorCode = &code
			result.ErrorMessage = &message
			results = append(results, result)
			continue
		}
		if operation.EntityType != "inventory_item" && operation.EntityType != "storage_location" {
			code := "INVALID_ENTITY_TYPE"
			message := "entity_type must be inventory_item or storage_location."
			result.Status = "FAILED"
			result.ErrorCode = &code
			result.ErrorMessage = &message
			results = append(results, result)
			continue
		}

		payload, err := json.Marshal(operation.Payload)
		if err != nil {
			payload = []byte(`{}`)
		}
		err = db.WithUserHouseholdTx(ctx, s.pool, userID, operation.HouseholdID, func(tx pgx.Tx) error {
			if _, _, err := households.RequireActiveMemberTx(ctx, tx, operation.HouseholdID, userID); err != nil {
				return err
			}
			var operationID uuid.UUID
			err := tx.QueryRow(ctx, `
				SELECT id FROM sync_operations
				WHERE device_id = $1 AND idempotency_key = $2
			`, deviceID, operation.IdempotencyKey).Scan(&operationID)
			if err == nil {
				result.ID = &operationID
				result.Status = "PENDING"
				return nil
			}
			if !errors.Is(err, pgx.ErrNoRows) {
				return httpx.InternalError(fmt.Errorf("check sync operation replay: %w", err))
			}
			err = tx.QueryRow(ctx, `
				INSERT INTO sync_operations (
					device_id, user_id, household_id, operation_type, entity_type,
					entity_id, payload, idempotency_key, base_version, status
				)
				VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,'PENDING')
				RETURNING id
			`, deviceID, userID, operation.HouseholdID, operation.OperationType,
				operation.EntityType, operation.EntityID, payload,
				operation.IdempotencyKey, operation.BaseVersion).Scan(&operationID)
			if err != nil {
				return httpx.InternalError(fmt.Errorf("enqueue sync operation: %w", err))
			}
			result.ID = &operationID
			result.Status = "PENDING"
			return nil
		})
		if err != nil {
			result.Status = "FAILED"
			if apiErr, ok := err.(*httpx.AppError); ok {
				code := apiErr.Code
				message := apiErr.Message
				result.ErrorCode = &code
				result.ErrorMessage = &message
			} else {
				code := "SYNC_OPERATION_FAILED"
				message := err.Error()
				result.ErrorCode = &code
				result.ErrorMessage = &message
			}
		}
		results = append(results, result)
	}

	_ = db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, `UPDATE sync_devices SET last_synced_at = now() WHERE id = $1`, deviceID)
		return err
	})
	return &BatchResult{
		DeviceID:   deviceID,
		Results:    results,
		ServerTime: time.Now().UTC(),
	}, nil
}

func (s *Service) Changes(
	ctx context.Context,
	userID, householdID uuid.UUID,
	cursor string,
	limit int,
) (*ChangesPayload, error) {
	inventoryService, err := inventory.NewService(s.pool)
	if err != nil {
		return nil, err
	}
	items, _, err := inventoryService.List(ctx, userID, householdID, inventory.ListInventoryFilter{
		Status: "",
		Sort:   "updated_at",
		Order:  "desc",
	}, httpx.PaginationParams{Page: 1, Limit: limit})
	if err != nil {
		return nil, err
	}

	serverTime := time.Now().UTC()
	nextCursor := serverTime.Format(time.RFC3339Nano)
	payload := &ChangesPayload{
		ServerTime:            serverTime,
		NextCursor:            nextCursor,
		HasMore:               false,
		Households:            make([]any, 0),
		StorageLocations:      make([]any, 0),
		InventoryItems:        items,
		InventoryTransactions: make([]inventory.InventoryTransaction, 0),
		ExpiryEvaluations:     make([]any, 0),
	}
	return payload, nil
}
