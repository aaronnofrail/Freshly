package expiry

import (
	"time"

	"github.com/freshly/api/internal/inventory"
	"github.com/google/uuid"
)

const (
	StatusCompleted = "COMPLETED"
	StatusUnknown   = "UNKNOWN"
)

const (
	DateBasisPackageDate        = "PACKAGE_DATE"
	DateBasisOpenedAt           = "OPENED_AT"
	DateBasisPurchaseDate       = "PURCHASE_DATE"
	DateBasisProductionDate     = "PRODUCTION_DATE"
	DateBasisEstimatedShelfLife = "ESTIMATED_SHELF_LIFE"
	DateBasisNone               = "NONE"
)

const DisclaimerText = "Expiry evaluations are decision-support estimates based on documented references and user-provided dates, not food safety certifications."

// TriggerEvaluationRequest matches the OpenAPI TriggerEvaluationRequest schema.
type TriggerEvaluationRequest struct {
	Force                    *bool   `json:"force"`
	StorageConditionOverride *string `json:"storage_condition_override"`
}

// Evaluation matches the OpenAPI ExpiryEvaluation schema.
type Evaluation = inventory.EvaluationSummary

// HouseholdPrioritySummary holds counts per priority bucket, keeping UNKNOWN and unevaluated distinct.
type HouseholdPrioritySummary struct {
	UrgentAttention int `json:"urgent_attention"`
	ConsumeSoon     int `json:"consume_soon"`
	Normal          int `json:"normal"`
	Unknown         int `json:"unknown"`
	Unevaluated     int `json:"unevaluated"`
}

// HouseholdExpiryPriorities matches the OpenAPI HouseholdExpiryPriorities schema.
type HouseholdExpiryPriorities struct {
	HouseholdID     uuid.UUID                 `json:"household_id"`
	Summary         HouseholdPrioritySummary  `json:"summary"`
	UrgentAttention []inventory.InventoryItem `json:"urgent_attention"`
	ConsumeSoon     []inventory.InventoryItem `json:"consume_soon"`
	Normal          []inventory.InventoryItem `json:"normal"`
	Unknown         []inventory.InventoryItem `json:"unknown"`
	Unevaluated     []inventory.InventoryItem `json:"unevaluated"`
}

type PlannerRecommendation struct {
	InventoryItemID     uuid.UUID `json:"inventory_item_id"`
	ItemName            string    `json:"item_name"`
	CategoryName        *string   `json:"category_name"`
	StorageLocationName *string   `json:"storage_location_name"`
	AvailableQuantity   float64   `json:"available_quantity"`
	Unit                string    `json:"unit"`
	Priority            string    `json:"priority"`
	DateBasis           *string   `json:"date_basis"`
	EvaluatedDate       *string   `json:"evaluated_date"`
	Reason              string    `json:"reason"`
	RecommendedAction   string    `json:"recommended_action"`
}

type PlannerRecommendationsPayload struct {
	HouseholdID     uuid.UUID               `json:"household_id"`
	Recommendations []PlannerRecommendation `json:"recommendations"`
	Disclaimer      string                  `json:"disclaimer"`
}

// Rule represents an active versioned shelf-life reference rule.
type Rule struct {
	ID                   uuid.UUID
	FoodProductID        *uuid.UUID
	CategoryID           *uuid.UUID
	FoodSubtype          *string
	StorageCondition     string
	ConditionRequirement map[string]any
	DurationValue        *int
	DurationUnit         *string
	SourceName           string
	SourceURL            *string
	EvidenceStatus       string
	Version              int
	EffectiveFrom        time.Time
	EffectiveUntil       *time.Time
}

// EngineInput captures all normalized facts fed into the deterministic rule engine.
type EngineInput struct {
	ItemID           uuid.UUID
	HouseholdID      uuid.UUID
	HouseholdTZ      string
	Name             string
	CategoryID       uuid.UUID
	CategorySlug     string
	FoodProductID    *uuid.UUID
	ProductName      *string
	StorageCondition string
	PurchaseDate     *time.Time
	PackageDate      *time.Time
	PackageDateType  string
	OpenedAt         *time.Time
	NowUTC           time.Time
}

// EngineOutput is the deterministic evaluation output before persistence.
type EngineOutput struct {
	EvaluationStatus   string
	Priority           string
	DateBasis          string
	EvaluatedDate      *time.Time
	Explanation        string
	MissingInformation []string
	RuleID             *uuid.UUID
	RuleReference      *string
	RuleVersion        *int
	InputSnapshot      map[string]any
	SetEstimatedEnd    bool
}
