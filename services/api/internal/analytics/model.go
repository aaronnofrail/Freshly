package analytics

import (
	"github.com/google/uuid"
)

type UnitQuantityTotal struct {
	Unit             string  `json:"unit"`
	Dimension        string  `json:"dimension"`
	TotalQuantity    float64 `json:"total_quantity"`
	TransactionCount int     `json:"transaction_count"`
}

type PriorityDistribution struct {
	UrgentAttention int `json:"urgent_attention"`
	ConsumeSoon     int `json:"consume_soon"`
	Normal          int `json:"normal"`
	Unknown         int `json:"unknown"`
	Unevaluated     int `json:"unevaluated"`
}

type MemberParticipation struct {
	UserID           uuid.UUID `json:"user_id"`
	DisplayName      string    `json:"display_name"`
	TransactionCount int       `json:"transaction_count"`
}

type DataCompleteness struct {
	IsComplete          bool    `json:"is_complete"`
	HasRecordedActivity bool    `json:"has_recorded_activity"`
	Notice              *string `json:"notice"`
}

type HouseholdOverview struct {
	HouseholdID          uuid.UUID             `json:"household_id"`
	Timezone             string                `json:"timezone"`
	Period               string                `json:"period"`
	StartDate            string                `json:"start_date"`
	EndDate              string                `json:"end_date"`
	ActiveItemCount      int                   `json:"active_item_count"`
	DepletedItemCount    int                   `json:"depleted_item_count"`
	PriorityDistribution PriorityDistribution  `json:"priority_distribution"`
	ConsumptionTotals    []UnitQuantityTotal   `json:"consumption_totals"`
	WasteTotals          []UnitQuantityTotal   `json:"waste_totals"`
	MemberParticipation  []MemberParticipation `json:"member_participation"`
	DataCompleteness     DataCompleteness      `json:"data_completeness"`
}
