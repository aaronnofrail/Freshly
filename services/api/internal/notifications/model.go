package notifications

import (
	"time"

	"github.com/google/uuid"
)

type Notification struct {
	ID               uuid.UUID  `json:"id"`
	UserID           uuid.UUID  `json:"user_id"`
	HouseholdID      *uuid.UUID `json:"household_id"`
	NotificationType string     `json:"notification_type"`
	Title            string     `json:"title"`
	Message          string     `json:"message"`
	ReferenceType    *string    `json:"reference_type"`
	ReferenceID      *uuid.UUID `json:"reference_id"`
	ReadAt           *time.Time `json:"read_at"`
	CreatedAt        time.Time  `json:"created_at"`
}

type Preferences struct {
	UserID                   uuid.UUID `json:"user_id"`
	PushEnabled              bool      `json:"push_enabled"`
	InAppEnabled             bool      `json:"in_app_enabled"`
	ExpiryAttentionEnabled   bool      `json:"expiry_attention_enabled"`
	HouseholdActivityEnabled bool      `json:"household_activity_enabled"`
	ScanCompletedEnabled     bool      `json:"scan_completed_enabled"`
	ReminderLeadDays         int       `json:"reminder_lead_days"`
	QuietHoursStart          *string   `json:"quiet_hours_start"`
	QuietHoursEnd            *string   `json:"quiet_hours_end"`
	UpdatedAt                time.Time `json:"updated_at"`
}

type UpdatePreferencesRequest struct {
	PushEnabled              *bool   `json:"push_enabled"`
	InAppEnabled             *bool   `json:"in_app_enabled"`
	ExpiryAttentionEnabled   *bool   `json:"expiry_attention_enabled"`
	HouseholdActivityEnabled *bool   `json:"household_activity_enabled"`
	ScanCompletedEnabled     *bool   `json:"scan_completed_enabled"`
	ReminderLeadDays         *int    `json:"reminder_lead_days"`
	QuietHoursStart          *string `json:"quiet_hours_start"`
	QuietHoursEnd            *string `json:"quiet_hours_end"`
}

type ReadAllResult struct {
	UpdatedCount int `json:"updated_count"`
}
