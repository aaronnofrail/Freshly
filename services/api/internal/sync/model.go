package sync

import (
	"encoding/json"
	"time"

	"github.com/freshly/api/internal/inventory"
	"github.com/google/uuid"
)

type Device struct {
	ID               uuid.UUID  `json:"id"`
	UserID           uuid.UUID  `json:"user_id"`
	DeviceIdentifier string     `json:"device_identifier"`
	Platform         string     `json:"platform"`
	LastSyncedAt     *time.Time `json:"last_synced_at"`
	CreatedAt        time.Time  `json:"created_at"`
	RevokedAt        *time.Time `json:"revoked_at"`
}

type OperationInput struct {
	IdempotencyKey string          `json:"idempotency_key"`
	HouseholdID    uuid.UUID       `json:"household_id"`
	OperationType  string          `json:"operation_type"`
	EntityType     string          `json:"entity_type"`
	EntityID       *uuid.UUID      `json:"entity_id"`
	BaseVersion    *int            `json:"base_version"`
	Payload        json.RawMessage `json:"payload"`
}

type OperationResult struct {
	ID             *uuid.UUID      `json:"id"`
	IdempotencyKey string          `json:"idempotency_key"`
	Status         string          `json:"status"`
	EntityID       *uuid.UUID      `json:"entity_id"`
	ServerVersion  *int            `json:"server_version"`
	ErrorCode      *string         `json:"error_code"`
	ErrorMessage   *string         `json:"error_message"`
	ServerResult   json.RawMessage `json:"server_result"`
	ProcessedAt    *time.Time      `json:"processed_at"`
}

type BatchResult struct {
	DeviceID   uuid.UUID         `json:"device_id"`
	Results    []OperationResult `json:"results"`
	ServerTime time.Time         `json:"server_time"`
}

type ChangesPayload struct {
	ServerTime            time.Time                        `json:"server_time"`
	NextCursor            string                           `json:"next_cursor"`
	HasMore               bool                             `json:"has_more"`
	Households            []any                            `json:"households"`
	StorageLocations      []any                            `json:"storage_locations"`
	InventoryItems        []inventory.InventoryItem        `json:"inventory_items"`
	InventoryTransactions []inventory.InventoryTransaction `json:"inventory_transactions"`
	ExpiryEvaluations     []any                            `json:"expiry_evaluations"`
}
