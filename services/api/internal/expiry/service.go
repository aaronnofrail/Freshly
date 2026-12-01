package expiry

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
		return nil, errors.New("expiry service requires database pool")
	}
	return &Service{pool: pool}, nil
}

func (s *Service) EvaluateItemTx(
	ctx context.Context,
	tx pgx.Tx,
	householdID, itemID uuid.UUID,
	storageConditionOverride string,
) (*inventory.EvaluationSummary, error) {
	var (
		name, categorySlug, storageCondition, packageDateType, householdTZ string
		categoryID                                                         uuid.UUID
		foodProductID                                                      *uuid.UUID
		purchaseDate, packageDate                                          *time.Time
		openedAt                                                           *time.Time
	)

	err := tx.QueryRow(ctx, `
		SELECT ii.name, ii.category_id, fc.slug,
		       COALESCE(sl.storage_type, 'UNKNOWN'),
		       ii.food_product_id, ii.purchase_date, ii.package_date,
		       ii.package_date_type, ii.opened_at, h.timezone
		FROM inventory_items ii
		JOIN food_categories fc ON fc.id = ii.category_id
		LEFT JOIN storage_locations sl ON sl.id = ii.storage_location_id
		JOIN households h ON h.id = ii.household_id
		WHERE ii.id = $1 AND ii.household_id = $2
	`, itemID, householdID).Scan(
		&name, &categoryID, &categorySlug, &storageCondition,
		&foodProductID, &purchaseDate, &packageDate,
		&packageDateType, &openedAt, &householdTZ,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.NotFound("INVENTORY_ITEM_NOT_FOUND", "Inventory item not found.")
		}
		return nil, httpx.InternalError(fmt.Errorf("load expiry input: %w", err))
	}

	if override := strings.ToUpper(strings.TrimSpace(storageConditionOverride)); override != "" {
		storageCondition = override
	}
	storageCondition = normalizeStorageCondition(storageCondition)

	rules, err := s.loadRules(ctx, tx, householdID, itemID, foodProductID, categoryID)
	if err != nil {
		return nil, err
	}

	output := EvaluateDeterministic(EngineInput{
		ItemID:           itemID,
		HouseholdID:      householdID,
		HouseholdTZ:      householdTZ,
		Name:             name,
		CategoryID:       categoryID,
		CategorySlug:     categorySlug,
		FoodProductID:    foodProductID,
		StorageCondition: storageCondition,
		PurchaseDate:     purchaseDate,
		PackageDate:      packageDate,
		PackageDateType:  packageDateType,
		OpenedAt:         openedAt,
		NowUTC:           time.Now().UTC(),
	}, rules)

	var missingJSON, snapshotJSON []byte
	missingJSON, err = json.Marshal(output.MissingInformation)
	if err != nil {
		return nil, httpx.InternalError(fmt.Errorf("marshal missing information: %w", err))
	}
	snapshotJSON, err = json.Marshal(output.InputSnapshot)
	if err != nil {
		return nil, httpx.InternalError(fmt.Errorf("marshal evaluation snapshot: %w", err))
	}

	var evaluationID uuid.UUID
	var evaluatedDate *time.Time
	err = tx.QueryRow(ctx, `
		INSERT INTO expiry_evaluations (
			household_id, inventory_item_id, evaluation_status, priority,
			date_basis, evaluated_date, explanation, missing_information,
			shelf_life_rule_id, rule_version, input_snapshot
		)
		VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)
		RETURNING id
	`, householdID, itemID, output.EvaluationStatus, output.Priority,
		output.DateBasis, output.EvaluatedDate, output.Explanation,
		missingJSON, output.RuleID, output.RuleVersion, snapshotJSON,
	).Scan(&evaluationID)
	if err != nil {
		return nil, httpx.InternalError(fmt.Errorf("persist expiry evaluation: %w", err))
	}

	if output.EvaluatedDate != nil {
		evaluatedDate = output.EvaluatedDate
	}
	if output.SetEstimatedEnd && output.EvaluatedDate != nil {
		if _, err := tx.Exec(ctx, `
			UPDATE inventory_items
			SET estimated_shelf_life_end = $1, version = version + 1
			WHERE id = $2 AND household_id = $3
		`, *evaluatedDate, itemID, householdID); err != nil {
			return nil, httpx.InternalError(fmt.Errorf("update estimated shelf life: %w", err))
		}
	}

	evaluatedDateString := (*string)(nil)
	if evaluatedDate != nil {
		value := evaluatedDate.Format("2006-01-02")
		evaluatedDateString = &value
	}
	ruleReference := (*string)(nil)
	ruleVersion := (*string)(nil)
	if output.RuleReference != nil {
		ruleReference = output.RuleReference
	}
	if output.RuleVersion != nil {
		value := fmt.Sprintf("%d", *output.RuleVersion)
		ruleVersion = &value
	}

	return &inventory.EvaluationSummary{
		ID:                 evaluationID,
		HouseholdID:        householdID,
		InventoryItemID:    itemID,
		EvaluationStatus:   output.EvaluationStatus,
		Priority:           output.Priority,
		DateBasis:          output.DateBasis,
		EvaluatedDate:      evaluatedDateString,
		Explanation:        output.Explanation,
		MissingInformation: output.MissingInformation,
		ShelfLifeRuleID:    output.RuleID,
		RuleReference:      ruleReference,
		RuleVersion:        ruleVersion,
		InputSnapshot:      output.InputSnapshot,
		Disclaimer:         DisclaimerText,
		EvaluatedAt:        time.Now().UTC(),
	}, nil
}

func normalizeStorageCondition(value string) string {
	switch strings.ToUpper(strings.TrimSpace(value)) {
	case "REFRIGERATED", "FROZEN", "ROOM_TEMPERATURE", "PANTRY", "OTHER":
		return strings.ToUpper(strings.TrimSpace(value))
	default:
		return "UNKNOWN"
	}
}

func (s *Service) loadRules(
	ctx context.Context,
	tx pgx.Tx,
	householdID, itemID uuid.UUID,
	foodProductID *uuid.UUID,
	categoryID uuid.UUID,
) ([]Rule, error) {
	_ = householdID
	_ = itemID

	rows, err := tx.Query(ctx, `
		SELECT id, food_product_id, category_id, food_subtype,
		       storage_condition, condition_requirement,
		       duration_value, duration_unit, source_name, source_url,
		       evidence_status, version, effective_from, effective_until
		FROM shelf_life_rules
		WHERE is_active = TRUE
		  AND evidence_status = 'VERIFIED'
		  AND effective_from <= now()
		  AND (effective_until IS NULL OR effective_until > now())
		  AND (
		    food_product_id = $1
		    OR category_id = $2
		    OR food_subtype IS NOT NULL
		  )
		ORDER BY effective_from DESC, version DESC
	`, foodProductID, categoryID)
	if err != nil {
		return nil, httpx.InternalError(fmt.Errorf("load shelf-life rules: %w", err))
	}
	defer rows.Close()

	rules := make([]Rule, 0)
	for rows.Next() {
		var rule Rule
		var conditionJSON []byte
		if err := rows.Scan(
			&rule.ID, &rule.FoodProductID, &rule.CategoryID, &rule.FoodSubtype,
			&rule.StorageCondition, &conditionJSON,
			&rule.DurationValue, &rule.DurationUnit, &rule.SourceName, &rule.SourceURL,
			&rule.EvidenceStatus, &rule.Version, &rule.EffectiveFrom, &rule.EffectiveUntil,
		); err != nil {
			return nil, httpx.InternalError(fmt.Errorf("scan shelf-life rule: %w", err))
		}
		rule.ConditionRequirement = map[string]any{}
		if len(conditionJSON) > 0 {
			if err := json.Unmarshal(conditionJSON, &rule.ConditionRequirement); err != nil {
				return nil, httpx.InternalError(fmt.Errorf("decode rule condition: %w", err))
			}
		}
		rules = append(rules, rule)
	}
	if err := rows.Err(); err != nil {
		return nil, httpx.InternalError(fmt.Errorf("iterate shelf-life rules: %w", err))
	}
	return rules, nil
}

func (s *Service) TriggerItem(
	ctx context.Context,
	userID, householdID, itemID uuid.UUID,
	req TriggerEvaluationRequest,
) (*inventory.EvaluationSummary, error) {
	var result *inventory.EvaluationSummary
	override := ""
	if req.StorageConditionOverride != nil {
		override = *req.StorageConditionOverride
	}
	err := db.WithUserHouseholdTx(ctx, s.pool, userID, householdID, func(tx pgx.Tx) error {
		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}
		var count int
		if err := tx.QueryRow(ctx, `
			SELECT COUNT(*)
			FROM inventory_items
			WHERE id = $1 AND household_id = $2
		`, itemID, householdID).Scan(&count); err != nil {
			return httpx.InternalError(fmt.Errorf("verify inventory item: %w", err))
		}
		if count == 0 {
			return httpx.NotFound("INVENTORY_ITEM_NOT_FOUND", "Inventory item not found.")
		}
		evaluation, err := s.EvaluateItemTx(ctx, tx, householdID, itemID, override)
		if err != nil {
			return err
		}
		result = evaluation
		return nil
	})
	if err != nil {
		return nil, err
	}
	return result, nil
}

func (s *Service) TriggerItemByID(
	ctx context.Context,
	userID, itemID uuid.UUID,
	req TriggerEvaluationRequest,
) (*inventory.EvaluationSummary, error) {
	var householdID uuid.UUID
	err := s.pool.QueryRow(ctx, `
		SELECT household_id
		FROM inventory_items
		WHERE id = $1
	`, itemID).Scan(&householdID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.NotFound("INVENTORY_ITEM_NOT_FOUND", "Inventory item not found.")
		}
		return nil, httpx.InternalError(fmt.Errorf("resolve inventory household: %w", err))
	}
	return s.TriggerItem(ctx, userID, householdID, itemID, req)
}
