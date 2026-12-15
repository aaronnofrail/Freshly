package analytics

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/freshly/api/internal/db"
	"github.com/freshly/api/internal/households"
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
		return nil, errors.New("analytics service requires database pool")
	}
	return &Service{pool: pool}, nil
}

func resolvePeriod(period, startDate, endDate string) (time.Time, time.Time, string, error) {
	today := time.Now().UTC()
	end := time.Date(today.Year(), today.Month(), today.Day(), 0, 0, 0, 0, time.UTC)
	start := end
	switch period {
	case "", "30d":
		start = end.AddDate(0, 0, -29)
		period = "30d"
	case "7d":
		start = end.AddDate(0, 0, -6)
	case "90d":
		start = end.AddDate(0, 0, -89)
	case "custom":
		parsedStart, err := time.Parse("2006-01-02", startDate)
		if err != nil {
			return time.Time{}, time.Time{}, "", httpx.UnprocessableEntity("VALIDATION_ERROR", "start_date is required for custom period.",
				httpx.FieldError("start_date", "INVALID_DATE", "must use YYYY-MM-DD"))
		}
		parsedEnd, err := time.Parse("2006-01-02", endDate)
		if err != nil {
			return time.Time{}, time.Time{}, "", httpx.UnprocessableEntity("VALIDATION_ERROR", "end_date is required for custom period.",
				httpx.FieldError("end_date", "INVALID_DATE", "must use YYYY-MM-DD"))
		}
		if parsedEnd.Before(parsedStart) {
			return time.Time{}, time.Time{}, "", httpx.BadRequest("INVALID_DATE_RANGE", "end_date must not precede start_date.")
		}
		start, end = parsedStart, parsedEnd
	default:
		return time.Time{}, time.Time{}, "", httpx.UnprocessableEntity("VALIDATION_ERROR", "Invalid analytics period.",
			httpx.FieldError("period", "INVALID_PERIOD", "must be 7d, 30d, 90d, or custom"))
	}
	return start, end, period, nil
}

func (s *Service) HouseholdOverview(
	ctx context.Context,
	userID, householdID uuid.UUID,
	period, startDate, endDate string,
) (*HouseholdOverview, error) {
	start, end, period, err := resolvePeriod(period, startDate, endDate)
	if err != nil {
		return nil, err
	}
	result := &HouseholdOverview{
		HouseholdID:         householdID,
		Timezone:            "UTC",
		Period:              period,
		StartDate:           start.Format("2006-01-02"),
		EndDate:             end.Format("2006-01-02"),
		ConsumptionTotals:   make([]UnitQuantityTotal, 0),
		WasteTotals:         make([]UnitQuantityTotal, 0),
		MemberParticipation: make([]MemberParticipation, 0),
	}

	err = db.WithUserHouseholdTx(ctx, s.pool, userID, householdID, func(tx pgx.Tx) error {
		_, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID)
		if err != nil {
			return err
		}
		if err := tx.QueryRow(ctx, `SELECT timezone FROM households WHERE id = $1`, householdID).Scan(&result.Timezone); err != nil {
			return httpx.InternalError(fmt.Errorf("load household timezone: %w", err))
		}
		if err := tx.QueryRow(ctx, `
			SELECT COUNT(*) FILTER (WHERE status = 'ACTIVE'),
			       COUNT(*) FILTER (WHERE status = 'DEPLETED')
			FROM inventory_items WHERE household_id = $1
		`, householdID).Scan(&result.ActiveItemCount, &result.DepletedItemCount); err != nil {
			return httpx.InternalError(fmt.Errorf("count inventory statuses: %w", err))
		}

		priorityRows, err := tx.Query(ctx, `
			SELECT COALESCE(le.priority, 'UNEVALUATED'), COUNT(*)
			FROM inventory_items ii
			LEFT JOIN LATERAL (
				SELECT priority FROM expiry_evaluations
				WHERE inventory_item_id = ii.id
				ORDER BY evaluated_at DESC, created_at DESC
				LIMIT 1
			) le ON TRUE
			WHERE ii.household_id = $1 AND ii.status = 'ACTIVE'
			GROUP BY COALESCE(le.priority, 'UNEVALUATED')
		`, householdID)
		if err != nil {
			return httpx.InternalError(fmt.Errorf("count priority distribution: %w", err))
		}
		defer priorityRows.Close()
		for priorityRows.Next() {
			var priority string
			var count int
			if err := priorityRows.Scan(&priority, &count); err != nil {
				return httpx.InternalError(fmt.Errorf("scan priority distribution: %w", err))
			}
			switch priority {
			case "URGENT_ATTENTION":
				result.PriorityDistribution.UrgentAttention = count
			case "CONSUME_SOON":
				result.PriorityDistribution.ConsumeSoon = count
			case "NORMAL":
				result.PriorityDistribution.Normal = count
			case "UNKNOWN":
				result.PriorityDistribution.Unknown = count
			default:
				result.PriorityDistribution.Unevaluated = count
			}
		}

		endExclusive := end.AddDate(0, 0, 1)

		if err := loadCombinedUnitTotals(ctx, tx, householdID, start, endExclusive, &result.ConsumptionTotals, &result.WasteTotals); err != nil {
			return err
		}

		memberRows, err := tx.Query(ctx, `
			SELECT t.actor_user_id, COALESCE(u.display_name, u.email), COUNT(*)
			FROM inventory_transactions t
			JOIN users u ON u.id = t.actor_user_id
			WHERE t.household_id = $1
			  AND t.created_at >= $2
			  AND t.created_at < $3
			GROUP BY t.actor_user_id, u.display_name, u.email
			ORDER BY COUNT(*) DESC
		`, householdID, start, endExclusive)
		if err != nil {
			return httpx.InternalError(fmt.Errorf("load member participation: %w", err))
		}
		defer memberRows.Close()
		for memberRows.Next() {
			var member MemberParticipation
			if err := memberRows.Scan(&member.UserID, &member.DisplayName, &member.TransactionCount); err != nil {
				return httpx.InternalError(fmt.Errorf("scan member participation: %w", err))
			}
			result.MemberParticipation = append(result.MemberParticipation, member)
		}

		expected := int(end.Sub(start).Hours()/24) + 1
		var recordedDays int
		if err := tx.QueryRow(ctx, `
			SELECT COUNT(DISTINCT created_at::date)
			FROM inventory_transactions
			WHERE household_id = $1
			  AND created_at >= $2
			  AND created_at < $3
		`, householdID, start, endExclusive).Scan(&recordedDays); err != nil {
			return httpx.InternalError(fmt.Errorf("count recorded days: %w", err))
		}
		result.DataCompleteness = DataCompleteness{
			IsComplete:          recordedDays >= expected,
			HasRecordedActivity: recordedDays > 0,
		}
		if recordedDays == 0 {
			notice := "No ledger activity was recorded in this period."
			result.DataCompleteness.Notice = &notice
		} else if recordedDays < expected {
			notice := "Partial period activity only; analytics are incomplete."
			result.DataCompleteness.Notice = &notice
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return result, nil
}

func loadCombinedUnitTotals(
	ctx context.Context,
	tx pgx.Tx,
	householdID uuid.UUID,
	start, endExclusive time.Time,
	consumptionOutput *[]UnitQuantityTotal,
	wasteOutput *[]UnitQuantityTotal,
) error {
	rows, err := tx.Query(ctx, `
		SELECT t.transaction_type, ii.unit_code, mu.dimension,
		       COALESCE(SUM(ABS(t.quantity_delta)), 0)::float8,
		       COUNT(*)
		FROM inventory_transactions t
		JOIN inventory_items ii ON ii.id = t.inventory_item_id
		JOIN measurement_units mu ON mu.code = ii.unit_code
		WHERE t.household_id = $1
		  AND t.transaction_type IN ('CONSUMED', 'WASTED')
		  AND t.created_at >= $2
		  AND t.created_at < $3
		GROUP BY t.transaction_type, ii.unit_code, mu.dimension
		ORDER BY t.transaction_type, ii.unit_code
	`, householdID, start, endExclusive)
	if err != nil {
		return httpx.InternalError(fmt.Errorf("load consumption and waste totals: %w", err))
	}
	defer rows.Close()
	for rows.Next() {
		var (
			txType string
			total  UnitQuantityTotal
		)
		if err := rows.Scan(&txType, &total.Unit, &total.Dimension, &total.TotalQuantity, &total.TransactionCount); err != nil {
			return httpx.InternalError(fmt.Errorf("scan unit totals: %w", err))
		}
		if txType == "CONSUMED" {
			*consumptionOutput = append(*consumptionOutput, total)
		} else {
			*wasteOutput = append(*wasteOutput, total)
		}
	}
	return rows.Err()
}
