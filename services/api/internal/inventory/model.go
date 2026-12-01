package inventory

import (
	"context"
	"strings"
	"time"

	"github.com/freshly/api/internal/httpx"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

const (
	StatusActive   = "ACTIVE"
	StatusDepleted = "DEPLETED"
	StatusArchived = "ARCHIVED"
)

const (
	TxInitialStock = "INITIAL_STOCK"
	TxConsumed     = "CONSUMED"
	TxWasted       = "WASTED"
	TxAdjusted     = "ADJUSTED"
	TxRestocked    = "RESTOCKED"
)

const (
	PriorityUrgentAttention = "URGENT_ATTENTION"
	PriorityConsumeSoon     = "CONSUME_SOON"
	PriorityNormal          = "NORMAL"
	PriorityUnknown         = "UNKNOWN"
)

// EvaluationSummary matches the OpenAPI ExpiryEvaluation schema embedded in InventoryItem.
type EvaluationSummary struct {
	ID                 uuid.UUID      `json:"id"`
	HouseholdID        uuid.UUID      `json:"household_id"`
	InventoryItemID    uuid.UUID      `json:"inventory_item_id"`
	EvaluationStatus   string         `json:"evaluation_status"`
	Priority           string         `json:"priority"`
	DateBasis          string         `json:"date_basis"`
	EvaluatedDate      *string        `json:"evaluated_date"`
	Explanation        string         `json:"explanation"`
	MissingInformation []string       `json:"missing_information"`
	ShelfLifeRuleID    *uuid.UUID     `json:"shelf_life_rule_id"`
	RuleReference      *string        `json:"rule_reference"`
	RuleVersion        *string        `json:"rule_version"`
	InputSnapshot      map[string]any `json:"input_snapshot,omitempty"`
	Disclaimer         string         `json:"disclaimer,omitempty"`
	EvaluatedAt        time.Time      `json:"evaluated_at"`
}

// Evaluator runs deterministic expiry evaluation inside an active database transaction.
type Evaluator interface {
	EvaluateItemTx(ctx context.Context, tx pgx.Tx, householdID, itemID uuid.UUID, storageConditionOverride string) (*EvaluationSummary, error)
}

// InventoryItem matches the OpenAPI InventoryItem schema.
type InventoryItem struct {
	ID                    uuid.UUID          `json:"id"`
	HouseholdID           uuid.UUID          `json:"household_id"`
	FoodProductID         *uuid.UUID         `json:"food_product_id"`
	Name                  string             `json:"name"`
	CategoryID            uuid.UUID          `json:"category_id"`
	CategoryName          *string            `json:"category_name"`
	Quantity              float64            `json:"quantity"`
	Unit                  string             `json:"unit"`
	StorageLocationID     *uuid.UUID         `json:"storage_location_id"`
	StorageLocationName   *string            `json:"storage_location_name"`
	StorageCondition      string             `json:"storage_condition"`
	PurchaseDate          *string            `json:"purchase_date"`
	PackageDate           *string            `json:"package_date"`
	PackageDateType       string             `json:"package_date_type"`
	OpenedAt              *time.Time         `json:"opened_at"`
	EstimatedShelfLifeEnd *string            `json:"estimated_shelf_life_end"`
	Notes                 *string            `json:"notes"`
	Status                string             `json:"status"`
	Priority              string             `json:"priority"`
	LatestEvaluation      *EvaluationSummary `json:"latest_evaluation"`
	Version               int                `json:"version"`
	CreatedBy             uuid.UUID          `json:"created_by"`
	CreatedAt             time.Time          `json:"created_at"`
	UpdatedAt             time.Time          `json:"updated_at"`
}

// InventoryTransaction matches the OpenAPI InventoryTransaction schema.
type InventoryTransaction struct {
	ID              uuid.UUID      `json:"id"`
	HouseholdID     uuid.UUID      `json:"household_id"`
	InventoryItemID uuid.UUID      `json:"inventory_item_id"`
	ItemName        *string        `json:"item_name"`
	TransactionType string         `json:"transaction_type"`
	QuantityDelta   float64        `json:"quantity_delta"`
	QuantityBefore  float64        `json:"quantity_before"`
	QuantityAfter   float64        `json:"quantity_after"`
	Unit            string         `json:"unit"`
	Reason          *string        `json:"reason"`
	Notes           *string        `json:"notes"`
	ActorUserID     uuid.UUID      `json:"actor_user_id"`
	IdempotencyKey  *string        `json:"idempotency_key"`
	OccurredAt      time.Time      `json:"occurred_at"`
	Metadata        map[string]any `json:"metadata"`
	CreatedAt       time.Time      `json:"created_at"`
}

// StockMutationResult matches the OpenAPI StockMutationResult schema.
type StockMutationResult struct {
	Item        InventoryItem        `json:"item"`
	Transaction InventoryTransaction `json:"transaction"`
}

// CreateInventoryItemRequest is the payload for POST /households/{id}/inventory.
type CreateInventoryItemRequest struct {
	FoodProductID     *string `json:"food_product_id"`
	Name              string  `json:"name"`
	CategoryID        string  `json:"category_id"`
	Quantity          float64 `json:"quantity"`
	Unit              string  `json:"unit"`
	StorageLocationID *string `json:"storage_location_id"`
	StorageCondition  *string `json:"storage_condition"`
	PurchaseDate      *string `json:"purchase_date"`
	PackageDate       *string `json:"package_date"`
	PackageDateType   *string `json:"package_date_type"`
	OpenedAt          *string `json:"opened_at"`
	Notes             *string `json:"notes"`
	IdempotencyKey    *string `json:"idempotency_key"`
}

// UpdateInventoryItemRequest is the payload for PATCH /inventory/{id}.
type UpdateInventoryItemRequest struct {
	ExpectedVersion   *int                 `json:"expected_version"`
	FoodProductID     httpx.OptionalString `json:"food_product_id"`
	Name              *string              `json:"name"`
	CategoryID        *string              `json:"category_id"`
	StorageLocationID httpx.OptionalString `json:"storage_location_id"`
	StorageCondition  httpx.OptionalString `json:"storage_condition"`
	PurchaseDate      httpx.OptionalString `json:"purchase_date"`
	PackageDate       httpx.OptionalString `json:"package_date"`
	PackageDateType   httpx.OptionalString `json:"package_date_type"`
	OpenedAt          httpx.OptionalString `json:"opened_at"`
	Notes             httpx.OptionalString `json:"notes"`
}

// CreateConsumptionRequest is the payload for POST /inventory/{id}/consumption-records.
type CreateConsumptionRequest struct {
	Quantity        float64 `json:"quantity"`
	Unit            string  `json:"unit"`
	ConsumedAt      *string `json:"consumed_at"`
	Notes           *string `json:"notes"`
	ExpectedVersion *int    `json:"expected_version"`
	IdempotencyKey  *string `json:"idempotency_key"`
}

// CreateWasteRequest is the payload for POST /inventory/{id}/waste-records.
type CreateWasteRequest struct {
	Quantity        float64 `json:"quantity"`
	Unit            string  `json:"unit"`
	WastedAt        *string `json:"wasted_at"`
	Reason          string  `json:"reason"`
	Notes           *string `json:"notes"`
	ExpectedVersion *int    `json:"expected_version"`
	IdempotencyKey  *string `json:"idempotency_key"`
}

// CreateAdjustmentRequest is the payload for POST /inventory/{id}/adjustments.
type CreateAdjustmentRequest struct {
	TransactionType string  `json:"transaction_type"`
	QuantityDelta   float64 `json:"quantity_delta"`
	Unit            *string `json:"unit"`
	Reason          *string `json:"reason"`
	Notes           *string `json:"notes"`
	ExpectedVersion int     `json:"expected_version"`
	IdempotencyKey  *string `json:"idempotency_key"`
}

// ListInventoryFilter holds query filters for GET /households/{id}/inventory.
type ListInventoryFilter struct {
	Search            string
	CategoryID        *uuid.UUID
	StorageLocationID *uuid.UUID
	Priority          string
	Status            string
	Sort              string
	Order             string
}

// ListHistoryFilter holds query filters for consumption/waste history endpoints.
type ListHistoryFilter struct {
	StartDate       *time.Time
	EndDate         *time.Time
	Reason          string
	InventoryItemID *uuid.UUID
	ActorUserID     *uuid.UUID
	Sort            string
	Order           string
}

func IsValidPackageDateType(v string) bool {
	switch strings.ToUpper(strings.TrimSpace(v)) {
	case "EXPIRATION", "BEST_BEFORE", "USE_BY", "PRODUCTION", "PACKED_ON", "UNKNOWN":
		return true
	default:
		return false
	}
}

func IsValidStorageCondition(v string) bool {
	switch strings.ToUpper(strings.TrimSpace(v)) {
	case "REFRIGERATED", "FROZEN", "ROOM_TEMPERATURE", "PANTRY", "OTHER", "UNKNOWN":
		return true
	default:
		return false
	}
}

func IsValidInventoryStatus(v string) bool {
	switch strings.ToUpper(strings.TrimSpace(v)) {
	case StatusActive, StatusDepleted, StatusArchived:
		return true
	default:
		return false
	}
}

func IsValidPriority(v string) bool {
	switch strings.ToUpper(strings.TrimSpace(v)) {
	case PriorityUrgentAttention, PriorityConsumeSoon, PriorityNormal, PriorityUnknown:
		return true
	default:
		return false
	}
}

func IsValidWasteReason(v string) bool {
	switch strings.ToUpper(strings.TrimSpace(v)) {
	case "EXPIRED", "QUALITY_DETERIORATION", "LEFTOVER", "DAMAGED", "OTHER", "UNKNOWN":
		return true
	default:
		return false
	}
}

func IsValidTransactionType(v string) bool {
	switch strings.ToUpper(strings.TrimSpace(v)) {
	case TxInitialStock, TxConsumed, TxWasted, TxAdjusted, TxRestocked:
		return true
	default:
		return false
	}
}
