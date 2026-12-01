package catalog

import (
	"strings"
	"time"

	"github.com/google/uuid"
)

// FoodCategory represents a global food category from food_categories.
type FoodCategory struct {
	ID        uuid.UUID  `json:"id"`
	ParentID  *uuid.UUID `json:"parent_id"`
	Slug      string     `json:"slug"`
	Name      string     `json:"name"`
	SortOrder int        `json:"sort_order"`
}

// MeasurementUnit represents a canonical measurement unit from measurement_units.
type MeasurementUnit struct {
	Code      string `json:"code"`
	Name      string `json:"name"`
	Dimension string `json:"dimension"`
}

// FoodProduct represents a global catalog product from food_products.
type FoodProduct struct {
	ID              uuid.UUID      `json:"id"`
	CategoryID      uuid.UUID      `json:"category_id"`
	Name            string         `json:"name"`
	Brand           *string        `json:"brand"`
	Description     *string        `json:"description"`
	DefaultUnitCode *string        `json:"default_unit_code"`
	Metadata        map[string]any `json:"metadata"`
	Status          string         `json:"status"`
}

// StorageLocation represents a household storage location.
type StorageLocation struct {
	ID          uuid.UUID  `json:"id"`
	HouseholdID uuid.UUID  `json:"household_id"`
	Name        string     `json:"name"`
	StorageType string     `json:"storage_type"`
	CreatedAt   time.Time  `json:"created_at"`
	UpdatedAt   time.Time  `json:"updated_at"`
	ArchivedAt  *time.Time `json:"archived_at"`
}

// CreateStorageLocationRequest is the request payload for POST /households/{id}/storage-locations.
type CreateStorageLocationRequest struct {
	Name        string `json:"name"`
	StorageType string `json:"storage_type"`
}

// UpdateStorageLocationRequest is the request payload for PATCH /storage-locations/{id}.
type UpdateStorageLocationRequest struct {
	Name        *string `json:"name"`
	StorageType *string `json:"storage_type"`
}

// NormalizeStorageTypeForDB converts an API StorageLocationType (or DB storage_type)
// into the canonical PostgreSQL storage_locations.storage_type constraint value.
func NormalizeStorageTypeForDB(raw string) (string, bool) {
	switch strings.ToUpper(strings.TrimSpace(raw)) {
	case "REFRIGERATOR", "REFRIGERATED":
		return "REFRIGERATED", true
	case "FREEZER", "FROZEN":
		return "FROZEN", true
	case "PANTRY", "CABINET":
		return "PANTRY", true
	case "ROOM_TEMPERATURE":
		return "ROOM_TEMPERATURE", true
	case "OTHER":
		return "OTHER", true
	default:
		return "", false
	}
}

// StorageTypeToAPI maps a DB storage_locations.storage_type value to the OpenAPI StorageLocationType enum.
func StorageTypeToAPI(dbType string) string {
	switch strings.ToUpper(strings.TrimSpace(dbType)) {
	case "REFRIGERATED", "REFRIGERATOR":
		return "REFRIGERATOR"
	case "FROZEN", "FREEZER":
		return "FREEZER"
	case "PANTRY":
		return "PANTRY"
	case "ROOM_TEMPERATURE":
		return "ROOM_TEMPERATURE"
	case "OTHER":
		return "OTHER"
	default:
		return "OTHER"
	}
}

// StorageTypeToCondition maps a DB storage_locations.storage_type value to StorageCondition.
func StorageTypeToCondition(dbType *string) string {
	if dbType == nil {
		return "UNKNOWN"
	}
	switch strings.ToUpper(strings.TrimSpace(*dbType)) {
	case "REFRIGERATED", "REFRIGERATOR":
		return "REFRIGERATED"
	case "FROZEN", "FREEZER":
		return "FROZEN"
	case "PANTRY", "CABINET":
		return "PANTRY"
	case "ROOM_TEMPERATURE":
		return "ROOM_TEMPERATURE"
	case "OTHER":
		return "OTHER"
	default:
		return "UNKNOWN"
	}
}

// IsValidUnitDimension reports whether dimension matches measurement_units.dimension.
func IsValidUnitDimension(dimension string) bool {
	switch strings.ToUpper(strings.TrimSpace(dimension)) {
	case "MASS", "VOLUME", "COUNT", "PACKAGE":
		return true
	default:
		return false
	}
}
