package scans

import (
	"time"

	"github.com/freshly/api/internal/inventory"
	"github.com/google/uuid"
)

type Session struct {
	ScanSessionID            uuid.UUID  `json:"scan_session_id"`
	HouseholdID              uuid.UUID  `json:"household_id"`
	RequestedBy              uuid.UUID  `json:"requested_by"`
	Status                   string     `json:"status"`
	UploadURL                *string    `json:"upload_url"`
	UploadExpiresAt          *time.Time `json:"upload_expires_at"`
	ImageUploaded            bool       `json:"image_uploaded"`
	ErrorCode                *string    `json:"error_code"`
	ProcessingStartedAt      *time.Time `json:"processing_started_at"`
	ProcessingCompletedAt    *time.Time `json:"processing_completed_at"`
	ExpiresAt                *time.Time `json:"expires_at"`
	CreatedAt                time.Time  `json:"created_at"`
	UpdatedAt                time.Time  `json:"updated_at"`
	ConfirmedInventoryItemID *uuid.UUID `json:"confirmed_inventory_item_id,omitempty"`
}

type CreateRequest struct {
	ContentType   *string `json:"content_type"`
	FileSizeBytes *int64  `json:"file_size_bytes"`
	Filename      *string `json:"filename"`
}

type ConfirmRequest struct {
	CandidateID       *string `json:"candidate_id"`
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

type ConfirmResult struct {
	ScanSession        Session                        `json:"scan_session"`
	InventoryItem      inventory.InventoryItem        `json:"inventory_item"`
	InitialTransaction inventory.InventoryTransaction `json:"initial_transaction"`
}
