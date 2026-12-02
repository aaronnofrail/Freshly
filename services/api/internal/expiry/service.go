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

func (s *Service) ListEvaluations(
	ctx context.Context,
	userID, householdID, itemID uuid.UUID,
	page httpx.PaginationParams,
) ([]inventory.EvaluationSummary, int, error) {
	var (
		items []inventory.EvaluationSummary
		total int
	)
	err := db.WithUserHouseholdTx(ctx, s.pool, userID, householdID, func(tx pgx.Tx) error {
		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}
		if err := tx.QueryRow(ctx, `
			SELECT COUNT(*)
			FROM expiry_evaluations
			WHERE household_id = $1 AND inventory_item_id = $2
		`, householdID, itemID).Scan(&total); err != nil {
			return httpx.InternalError(fmt.Errorf("count expiry evaluations: %w", err))
		}
		rows, err := tx.Query(ctx, `
			SELECT ee.id, ee.household_id, ee.inventory_item_id, ee.evaluation_status,
			       ee.priority, ee.date_basis, TO_CHAR(ee.evaluated_date, 'YYYY-MM-DD'),
			       ee.explanation, ee.missing_information, ee.shelf_life_rule_id,
			       sr.source_name, ee.rule_version, ee.input_snapshot,
			       ee.evaluated_at
			FROM expiry_evaluations ee
			LEFT JOIN shelf_life_rules sr ON sr.id = ee.shelf_life_rule_id
			WHERE ee.household_id = $1 AND ee.inventory_item_id = $2
			ORDER BY ee.evaluated_at DESC, ee.created_at DESC
			LIMIT $3 OFFSET $4
		`, householdID, itemID, page.Limit, page.Offset())
		if err != nil {
			return httpx.InternalError(fmt.Errorf("list expiry evaluations: %w", err))
		}
		defer rows.Close()
		items = make([]inventory.EvaluationSummary, 0)
		for rows.Next() {
			evaluation, err := scanEvaluationRow(rows)
			if err != nil {
				return httpx.InternalError(fmt.Errorf("scan expiry evaluation: %w", err))
			}
			items = append(items, evaluation)
		}
		return rows.Err()
	})
	if err != nil {
		return nil, 0, err
	}
	return items, total, nil
}

func (s *Service) GetLatestEvaluation(
	ctx context.Context,
	userID, householdID, itemID uuid.UUID,
) (*inventory.EvaluationSummary, error) {
	var result *inventory.EvaluationSummary
	err := db.WithUserHouseholdTx(ctx, s.pool, userID, householdID, func(tx pgx.Tx) error {
		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}
		row := tx.QueryRow(ctx, `
			SELECT ee.id, ee.household_id, ee.inventory_item_id, ee.evaluation_status,
			       ee.priority, ee.date_basis, TO_CHAR(ee.evaluated_date, 'YYYY-MM-DD'),
			       ee.explanation, ee.missing_information, ee.shelf_life_rule_id,
			       sr.source_name, ee.rule_version, ee.input_snapshot, ee.evaluated_at
			FROM expiry_evaluations ee
			LEFT JOIN shelf_life_rules sr ON sr.id = ee.shelf_life_rule_id
			WHERE ee.household_id = $1 AND ee.inventory_item_id = $2
			ORDER BY ee.evaluated_at DESC, ee.created_at DESC
			LIMIT 1
		`, householdID, itemID)
		evaluation, err := scanEvaluationRow(row)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("EXPIRY_EVALUATION_NOT_FOUND", "No expiry evaluation exists for this inventory item.")
			}
			return httpx.InternalError(fmt.Errorf("load latest expiry evaluation: %w", err))
		}
		result = &evaluation
		return nil
	})
	if err != nil {
		return nil, err
	}
	return result, nil
}

func (s *Service) ListEvaluationsByID(
	ctx context.Context,
	userID, itemID uuid.UUID,
	page httpx.PaginationParams,
) ([]inventory.EvaluationSummary, int, error) {
	householdID, err := s.resolveItemHousehold(ctx, itemID)
	if err != nil {
		return nil, 0, err
	}
	return s.ListEvaluations(ctx, userID, householdID, itemID, page)
}

func (s *Service) GetLatestEvaluationByID(
	ctx context.Context,
	userID, itemID uuid.UUID,
) (*inventory.EvaluationSummary, error) {
	householdID, err := s.resolveItemHousehold(ctx, itemID)
	if err != nil {
		return nil, err
	}
	return s.GetLatestEvaluation(ctx, userID, householdID, itemID)
}

func (s *Service) resolveItemHousehold(ctx context.Context, itemID uuid.UUID) (uuid.UUID, error) {
	var householdID uuid.UUID
	err := s.pool.QueryRow(ctx, `
		SELECT household_id
		FROM inventory_items
		WHERE id = $1
	`, itemID).Scan(&householdID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return uuid.Nil, httpx.NotFound("INVENTORY_ITEM_NOT_FOUND", "Inventory item not found.")
		}
		return uuid.Nil, httpx.InternalError(fmt.Errorf("resolve inventory household: %w", err))
	}
	return householdID, nil
}

type evaluationRowScanner interface {
	Scan(dest ...any) error
}

func scanEvaluationRow(row evaluationRowScanner) (inventory.EvaluationSummary, error) {
	var (
		evaluation      inventory.EvaluationSummary
		evaluatedDate   *string
		rawMissing      []byte
		rawSnapshot     []byte
		ruleVersion     *int
		ruleVersionText *string
	)
	err := row.Scan(
		&evaluation.ID, &evaluation.HouseholdID, &evaluation.InventoryItemID,
		&evaluation.EvaluationStatus, &evaluation.Priority, &evaluation.DateBasis,
		&evaluatedDate, &evaluation.Explanation, &rawMissing,
		&evaluation.ShelfLifeRuleID, &evaluation.RuleReference,
		&ruleVersion, &rawSnapshot, &evaluation.EvaluatedAt,
	)
	if err != nil {
		return evaluation, err
	}
	evaluation.EvaluatedDate = evaluatedDate
	evaluation.MissingInformation = make([]string, 0)
	if len(rawMissing) > 0 {
		_ = json.Unmarshal(rawMissing, &evaluation.MissingInformation)
	}
	evaluation.InputSnapshot = map[string]any{}
	if len(rawSnapshot) > 0 {
		_ = json.Unmarshal(rawSnapshot, &evaluation.InputSnapshot)
	}
	if ruleVersion != nil {
		value := fmt.Sprintf("%d", *ruleVersion)
		ruleVersionText = &value
	}
	evaluation.RuleVersion = ruleVersionText
	evaluation.Disclaimer = DisclaimerText
	evaluation.EvaluatedAt = evaluation.EvaluatedAt.UTC()
	return evaluation, nil
}

func (s *Service) HouseholdPriorities(
	ctx context.Context,
	userID, householdID uuid.UUID,
	status, priority string,
) (*HouseholdExpiryPriorities, error) {
	inventoryService, err := inventory.NewService(s.pool)
	if err != nil {
		return nil, err
	}
	if status == "" {
		status = inventory.StatusActive
	}
	items, _, err := inventoryService.List(ctx, userID, householdID, inventory.ListInventoryFilter{
		Status:   status,
		Priority: priority,
		Sort:     "priority",
		Order:    "asc",
	}, httpx.PaginationParams{Page: 1, Limit: 1000})
	if err != nil {
		return nil, err
	}

	result := &HouseholdExpiryPriorities{
		HouseholdID:     householdID,
		UrgentAttention: []inventory.InventoryItem{},
		ConsumeSoon:     []inventory.InventoryItem{},
		Normal:          []inventory.InventoryItem{},
		Unknown:         []inventory.InventoryItem{},
		Unevaluated:     []inventory.InventoryItem{},
	}
	for _, item := range items {
		switch item.Priority {
		case inventory.PriorityUrgentAttention:
			result.UrgentAttention = append(result.UrgentAttention, item)
		case inventory.PriorityConsumeSoon:
			result.ConsumeSoon = append(result.ConsumeSoon, item)
		case inventory.PriorityNormal:
			result.Normal = append(result.Normal, item)
		default:
			if item.LatestEvaluation == nil {
				result.Unevaluated = append(result.Unevaluated, item)
			} else {
				result.Unknown = append(result.Unknown, item)
			}
		}
	}
	result.Summary.UrgentAttention = len(result.UrgentAttention)
	result.Summary.ConsumeSoon = len(result.ConsumeSoon)
	result.Summary.Normal = len(result.Normal)
	result.Summary.Unknown = len(result.Unknown)
	result.Summary.Unevaluated = len(result.Unevaluated)
	return result, nil
}

func (s *Service) PlannerRecommendations(
	ctx context.Context,
	userID, householdID uuid.UUID,
	categoryID, locationID *uuid.UUID,
	limit int,
) (*PlannerRecommendationsPayload, error) {
	inventoryService, err := inventory.NewService(s.pool)
	if err != nil {
		return nil, err
	}
	items, _, err := inventoryService.List(ctx, userID, householdID, inventory.ListInventoryFilter{
		CategoryID:        categoryID,
		StorageLocationID: locationID,
		Status:            inventory.StatusActive,
		Sort:              "priority",
		Order:             "asc",
	}, httpx.PaginationParams{Page: 1, Limit: limit})
	if err != nil {
		return nil, err
	}

	payload := &PlannerRecommendationsPayload{
		HouseholdID:     householdID,
		Recommendations: make([]PlannerRecommendation, 0),
		Disclaimer:      "Recommendations do not automatically modify inventory. Record consumption explicitly after use.",
	}
	for _, item := range items {
		var dateBasis, evaluatedDate *string
		reason := "This active inventory item has not been evaluated yet."
		if item.LatestEvaluation != nil {
			dateBasis = &item.LatestEvaluation.DateBasis
			evaluatedDate = item.LatestEvaluation.EvaluatedDate
			reason = item.LatestEvaluation.Explanation
		}
		recommendedAction := "Review this item and record consumption once used."
		switch item.Priority {
		case inventory.PriorityUrgentAttention:
			recommendedAction = "Prioritize for consumption today and confirm consumption through an inventory transaction."
		case inventory.PriorityConsumeSoon:
			recommendedAction = "Plan this item for consumption soon and confirm use explicitly."
		case inventory.PriorityNormal:
			recommendedAction = "Use according to your household plan and record consumption when used."
		case inventory.PriorityUnknown:
			recommendedAction = "Review missing or conflicting date information before choosing when to consume."
		}
		payload.Recommendations = append(payload.Recommendations, PlannerRecommendation{
			InventoryItemID:     item.ID,
			ItemName:            item.Name,
			CategoryName:        item.CategoryName,
			StorageLocationName: item.StorageLocationName,
			AvailableQuantity:   item.Quantity,
			Unit:                item.Unit,
			Priority:            item.Priority,
			DateBasis:           dateBasis,
			EvaluatedDate:       evaluatedDate,
			Reason:              reason,
			RecommendedAction:   recommendedAction,
		})
		if len(payload.Recommendations) >= limit {
			break
		}
	}
	return payload, nil
}
