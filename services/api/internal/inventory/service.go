package inventory

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"strconv"
	"strings"
	"time"

	"github.com/freshly/api/internal/activity"
	"github.com/freshly/api/internal/catalog"
	"github.com/freshly/api/internal/db"
	"github.com/freshly/api/internal/households"
	"github.com/freshly/api/internal/httpx"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

const defaultEvaluationDisclaimer = "Expiry evaluations are decision-support estimates based on documented references and user-provided dates, not food safety certifications."

// Service manages household inventory items, atomic stock mutations, and the append-only transaction ledger.
type Service struct {
	pool      *pgxpool.Pool
	evaluator Evaluator
}

// NewService constructs an inventory Service.
func NewService(pool *pgxpool.Pool) (*Service, error) {
	if pool == nil {
		return nil, errors.New("inventory service requires database pool")
	}
	return &Service{pool: pool}, nil
}

// SetEvaluator wires an optional deterministic expiry evaluator for automatic re-evaluation on item creation/edits.
func (s *Service) SetEvaluator(eval Evaluator) {
	s.evaluator = eval
}

// Create adds a new food batch to household inventory and atomically records its INITIAL_STOCK transaction.
func (s *Service) Create(
	ctx context.Context,
	userID, householdID uuid.UUID,
	idempotencyHeader string,
	req CreateInventoryItemRequest,
) (*InventoryItem, bool, error) {
	idempotencyKey, generatedKey, err := resolveIdempotencyKey(idempotencyHeader, req.IdempotencyKey)
	if err != nil {
		return nil, false, err
	}

	name := strings.TrimSpace(req.Name)
	unit := strings.TrimSpace(req.Unit)
	qty := roundQty(req.Quantity)

	var details []httpx.ErrorDetail
	if name == "" || len(name) > 200 {
		details = append(details, httpx.FieldError("name", "INVALID_NAME", "name must be between 1 and 200 characters"))
	}
	categoryID, err := uuid.Parse(strings.TrimSpace(req.CategoryID))
	if err != nil || categoryID == uuid.Nil {
		details = append(details, httpx.FieldError("category_id", "INVALID_CATEGORY_ID", "category_id must be a valid UUID"))
	}
	if math.IsNaN(qty) || math.IsInf(qty, 0) || qty <= 0 {
		details = append(details, httpx.FieldError("quantity", "INVALID_QUANTITY", "quantity must be greater than 0"))
	}
	if unit == "" {
		details = append(details, httpx.FieldError("unit", "INVALID_UNIT", "unit is required"))
	}

	var foodProductID *uuid.UUID
	if req.FoodProductID != nil && strings.TrimSpace(*req.FoodProductID) != "" {
		parsed, err := uuid.Parse(strings.TrimSpace(*req.FoodProductID))
		if err != nil || parsed == uuid.Nil {
			details = append(details, httpx.FieldError("food_product_id", "INVALID_UUID", "food_product_id must be a valid UUID"))
		} else {
			foodProductID = &parsed
		}
	}

	var storageLocationID *uuid.UUID
	if req.StorageLocationID != nil && strings.TrimSpace(*req.StorageLocationID) != "" {
		parsed, err := uuid.Parse(strings.TrimSpace(*req.StorageLocationID))
		if err != nil || parsed == uuid.Nil {
			details = append(details, httpx.FieldError("storage_location_id", "INVALID_UUID", "storage_location_id must be a valid UUID"))
		} else {
			storageLocationID = &parsed
		}
	}

	storageCondition := "UNKNOWN"
	if req.StorageCondition != nil && strings.TrimSpace(*req.StorageCondition) != "" {
		sc := strings.ToUpper(strings.TrimSpace(*req.StorageCondition))
		if !IsValidStorageCondition(sc) {
			details = append(details, httpx.FieldError("storage_condition", "INVALID_STORAGE_CONDITION", "invalid storage_condition"))
		} else {
			storageCondition = sc
		}
	}

	purchaseDate, err := parseOptionalDate(req.PurchaseDate)
	if err != nil {
		details = append(details, httpx.FieldError("purchase_date", "INVALID_DATE", "purchase_date must be YYYY-MM-DD"))
	}
	packageDate, err := parseOptionalDate(req.PackageDate)
	if err != nil {
		details = append(details, httpx.FieldError("package_date", "INVALID_DATE", "package_date must be YYYY-MM-DD"))
	}

	packageDateType := "UNKNOWN"
	if req.PackageDateType != nil && strings.TrimSpace(*req.PackageDateType) != "" {
		pdt := strings.ToUpper(strings.TrimSpace(*req.PackageDateType))
		if !IsValidPackageDateType(pdt) {
			details = append(details, httpx.FieldError("package_date_type", "INVALID_PACKAGE_DATE_TYPE", "invalid package_date_type"))
		} else {
			packageDateType = pdt
		}
	}

	openedAt, err := parseOptionalTime(req.OpenedAt)
	if err != nil {
		details = append(details, httpx.FieldError("opened_at", "INVALID_TIMESTAMP", "opened_at must be ISO 8601 date-time or YYYY-MM-DD"))
	}

	var notes *string
	if req.Notes != nil {
		trimmed := strings.TrimSpace(*req.Notes)
		if len(trimmed) > 1000 {
			details = append(details, httpx.FieldError("notes", "NOTES_TOO_LONG", "notes must not exceed 1000 characters"))
		} else if trimmed != "" {
			notes = &trimmed
		}
	}

	if len(details) > 0 {
		return nil, false, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}

	var (
		created  *InventoryItem
		replayed bool
	)
	err = db.WithUserHouseholdTx(ctx, s.pool, userID, householdID, func(tx pgx.Tx) error {
		_, hhStatus, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID)
		if err != nil {
			return err
		}
		if hhStatus != households.HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Archived households are read-only.")
		}

		// Idempotency replay check for caller-supplied keys.
		if !generatedKey {
			var existingItemID uuid.UUID
			var existingTxType string
			err := tx.QueryRow(ctx, `
				SELECT inventory_item_id, transaction_type
				FROM inventory_transactions
				WHERE household_id = $1 AND idempotency_key = $2
			`, householdID, idempotencyKey).Scan(&existingItemID, &existingTxType)
			if err == nil {
				if existingTxType != TxInitialStock {
					return httpx.Conflict("IDEMPOTENCY_KEY_CONFLICT", "Idempotency key was already used for a different operation.")
				}
				item, loadErr := loadItemByIDTx(ctx, tx, existingItemID)
				if loadErr != nil {
					return loadErr
				}
				created = item
				replayed = true
				return nil
			}
			if !errors.Is(err, pgx.ErrNoRows) {
				return httpx.InternalError(fmt.Errorf("check idempotency key: %w", err))
			}
		}

		if err := validateCatalogRefsTx(ctx, tx, categoryID, unit, foodProductID); err != nil {
			return err
		}

		if storageLocationID != nil {
			var locType string
			var archivedAt *time.Time
			err := tx.QueryRow(ctx, `
				SELECT storage_type, archived_at
				FROM storage_locations
				WHERE id = $1 AND household_id = $2
			`, *storageLocationID, householdID).Scan(&locType, &archivedAt)
			if err != nil {
				if errors.Is(err, pgx.ErrNoRows) {
					return httpx.UnprocessableEntity("VALIDATION_ERROR", "Invalid storage location.",
						httpx.FieldError("storage_location_id", "STORAGE_LOCATION_NOT_FOUND", "storage location does not belong to this household"))
				}
				return httpx.InternalError(fmt.Errorf("validate storage location: %w", err))
			}
			if archivedAt != nil {
				return httpx.Conflict("STORAGE_LOCATION_ARCHIVED", "Selected storage location is archived.")
			}
			if storageCondition == "UNKNOWN" {
				storageCondition = catalog.StorageTypeToCondition(&locType)
			}
		}

		var itemID uuid.UUID
		if err := tx.QueryRow(ctx, `
			INSERT INTO inventory_items (
				household_id, food_product_id, name, category_id, quantity, unit_code,
				storage_location_id, purchase_date, package_date, package_date_type,
				opened_at, notes, status, version, created_by
			)
			VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, 'ACTIVE', 1, $13)
			RETURNING id
		`, householdID, foodProductID, name, categoryID, qty, unit,
			storageLocationID, purchaseDate, packageDate, packageDateType,
			openedAt, notes, userID).Scan(&itemID); err != nil {
			return httpx.InternalError(fmt.Errorf("insert inventory item: %w", err))
		}

		now := time.Now().UTC()
		txMeta := map[string]any{
			"unit":        unit,
			"occurred_at": now.Format(time.RFC3339),
		}
		if notes != nil {
			txMeta["notes"] = *notes
		}
		rawMeta, _ := json.Marshal(txMeta)

		if _, err := tx.Exec(ctx, `
			INSERT INTO inventory_transactions (
				household_id, inventory_item_id, transaction_type,
				quantity_delta, quantity_before, quantity_after,
				reason, metadata, actor_user_id, idempotency_key
			)
			VALUES ($1, $2, 'INITIAL_STOCK', $3, 0, $3, NULL, $4::jsonb, $5, $6)
		`, householdID, itemID, qty, string(rawMeta), userID, idempotencyKey); err != nil {
			return httpx.InternalError(fmt.Errorf("insert initial stock transaction: %w", err))
		}

		if err := activity.RecordTx(ctx, tx, householdID, userID, "INVENTORY_ITEM_CREATED", "INVENTORY_ITEM", itemID, map[string]any{
			"name":     name,
			"quantity": qty,
			"unit":     unit,
		}); err != nil {
			return httpx.InternalError(err)
		}

		if s.evaluator != nil {
			override := ""
			if storageLocationID == nil && storageCondition != "UNKNOWN" {
				override = storageCondition
			}
			if _, evalErr := s.evaluator.EvaluateItemTx(ctx, tx, householdID, itemID, override); evalErr != nil {
				return evalErr
			}
		}

		loaded, loadErr := loadItemByIDTx(ctx, tx, itemID)
		if loadErr != nil {
			return loadErr
		}
		created = loaded
		return nil
	})
	if err != nil {
		return nil, false, err
	}
	return created, replayed, nil
}

// List returns paginated, filtered, sorted inventory items for a household.
func (s *Service) List(
	ctx context.Context,
	userID, householdID uuid.UUID,
	filter ListInventoryFilter,
	page httpx.PaginationParams,
) ([]InventoryItem, int, error) {
	statusFilter := strings.ToUpper(strings.TrimSpace(filter.Status))
	if statusFilter != "" && !IsValidInventoryStatus(statusFilter) {
		return nil, 0, httpx.BadRequest("INVALID_STATUS", "Invalid inventory status.",
			httpx.FieldError("status", "INVALID_STATUS", "must be ACTIVE, DEPLETED, or ARCHIVED"))
	}

	priorityFilter := strings.ToUpper(strings.TrimSpace(filter.Priority))
	if priorityFilter != "" && !IsValidPriority(priorityFilter) {
		return nil, 0, httpx.BadRequest("INVALID_PRIORITY", "Invalid expiry priority.",
			httpx.FieldError("priority", "INVALID_PRIORITY", "must be URGENT_ATTENTION, CONSUME_SOON, NORMAL, or UNKNOWN"))
	}

	orderClause, err := inventoryOrderClause(filter.Sort, filter.Order)
	if err != nil {
		return nil, 0, err
	}

	search := strings.TrimSpace(filter.Search)
	var catParam, locParam any
	if filter.CategoryID != nil && *filter.CategoryID != uuid.Nil {
		catParam = *filter.CategoryID
	}
	if filter.StorageLocationID != nil && *filter.StorageLocationID != uuid.Nil {
		locParam = *filter.StorageLocationID
	}

	var total int
	items := make([]InventoryItem, 0)
	err = db.WithUserHouseholdTx(ctx, s.pool, userID, householdID, func(tx pgx.Tx) error {
		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}

		// Skip the lateral evaluation join when not filtering by priority so COUNT(*) stays on inventory_items.
		if priorityFilter == "" {
			if err := tx.QueryRow(ctx, `
				SELECT COUNT(*)
				FROM inventory_items ii
				WHERE ii.household_id = $1
				  AND ($2 = '' OR ii.name ILIKE '%' || $2 || '%' OR COALESCE(ii.notes, '') ILIKE '%' || $2 || '%')
				  AND ($3::uuid IS NULL OR ii.category_id = $3::uuid)
				  AND ($4::uuid IS NULL OR ii.storage_location_id = $4::uuid)
				  AND ($5 = '' OR ii.status = $5)
			`, householdID, search, catParam, locParam, statusFilter).Scan(&total); err != nil {
				return httpx.InternalError(fmt.Errorf("count inventory items: %w", err))
			}
		} else {
			if err := tx.QueryRow(ctx, `
				SELECT COUNT(*)
				FROM inventory_items ii
				LEFT JOIN LATERAL (
					SELECT ee.priority
					FROM expiry_evaluations ee
					WHERE ee.inventory_item_id = ii.id
					ORDER BY ee.evaluated_at DESC, ee.created_at DESC
					LIMIT 1
				) le ON TRUE
				WHERE ii.household_id = $1
				  AND ($2 = '' OR ii.name ILIKE '%' || $2 || '%' OR COALESCE(ii.notes, '') ILIKE '%' || $2 || '%')
				  AND ($3::uuid IS NULL OR ii.category_id = $3::uuid)
				  AND ($4::uuid IS NULL OR ii.storage_location_id = $4::uuid)
				  AND ($5 = '' OR ii.status = $5)
				  AND COALESCE(le.priority, 'UNKNOWN') = $6
			`, householdID, search, catParam, locParam, statusFilter, priorityFilter).Scan(&total); err != nil {
				return httpx.InternalError(fmt.Errorf("count inventory items: %w", err))
			}
		}

		query := fmt.Sprintf(`
			%s
			WHERE ii.household_id = $1
			  AND ($2 = '' OR ii.name ILIKE '%%' || $2 || '%%' OR COALESCE(ii.notes, '') ILIKE '%%' || $2 || '%%')
			  AND ($3::uuid IS NULL OR ii.category_id = $3::uuid)
			  AND ($4::uuid IS NULL OR ii.storage_location_id = $4::uuid)
			  AND ($5 = '' OR ii.status = $5)
			  AND ($6 = '' OR COALESCE(le.priority, 'UNKNOWN') = $6)
			ORDER BY %s
			LIMIT $7 OFFSET $8
		`, baseInventorySelectSQL, orderClause)

		rows, err := tx.Query(ctx, query, householdID, search, catParam, locParam, statusFilter, priorityFilter, page.Limit, page.Offset())
		if err != nil {
			return httpx.InternalError(fmt.Errorf("list inventory items: %w", err))
		}
		defer rows.Close()

		for rows.Next() {
			item, scanErr := scanInventoryRow(rows)
			if scanErr != nil {
				return httpx.InternalError(fmt.Errorf("scan inventory item: %w", scanErr))
			}
			items = append(items, *item)
		}
		if err := rows.Err(); err != nil {
			return httpx.InternalError(fmt.Errorf("iterate inventory items: %w", err))
		}
		return nil
	})
	if err != nil {
		return nil, 0, err
	}
	return items, total, nil
}

// Get retrieves a single inventory item and its latest expiry evaluation.
func (s *Service) Get(ctx context.Context, userID, itemID uuid.UUID) (*InventoryItem, error) {
	var item *InventoryItem
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		loaded, loadErr := loadItemByIDTx(ctx, tx, itemID)
		if loadErr != nil {
			return loadErr
		}
		if _, _, err := households.RequireActiveMemberTx(ctx, tx, loaded.HouseholdID, userID); err != nil {
			return err
		}
		item = loaded
		return nil
	})
	if err != nil {
		return nil, err
	}
	return item, nil
}

// Update modifies inventory item metadata/dates/location using optimistic concurrency (`expected_version`).
func (s *Service) Update(ctx context.Context, userID, itemID uuid.UUID, req UpdateInventoryItemRequest) (*InventoryItem, error) {
	var (
		updated *InventoryItem
		details []httpx.ErrorDetail
	)

	var newName *string
	if req.Name != nil {
		trimmed := strings.TrimSpace(*req.Name)
		if trimmed == "" || len(trimmed) > 200 {
			details = append(details, httpx.FieldError("name", "INVALID_NAME", "name must be between 1 and 200 characters"))
		} else {
			newName = &trimmed
		}
	}

	var newCatID *uuid.UUID
	if req.CategoryID != nil {
		parsed, err := uuid.Parse(strings.TrimSpace(*req.CategoryID))
		if err != nil || parsed == uuid.Nil {
			details = append(details, httpx.FieldError("category_id", "INVALID_CATEGORY_ID", "category_id must be a valid UUID"))
		} else {
			newCatID = &parsed
		}
	}

	var (
		setFoodProduct bool
		newFoodProdID  *uuid.UUID
	)
	if req.FoodProductID.Set {
		setFoodProduct = true
		if req.FoodProductID.Value != nil && strings.TrimSpace(*req.FoodProductID.Value) != "" {
			parsed, err := uuid.Parse(strings.TrimSpace(*req.FoodProductID.Value))
			if err != nil || parsed == uuid.Nil {
				details = append(details, httpx.FieldError("food_product_id", "INVALID_UUID", "food_product_id must be a valid UUID"))
			} else {
				newFoodProdID = &parsed
			}
		}
	}

	var (
		setStorageLoc bool
		newStorageLoc *uuid.UUID
	)
	if req.StorageLocationID.Set {
		setStorageLoc = true
		if req.StorageLocationID.Value != nil && strings.TrimSpace(*req.StorageLocationID.Value) != "" {
			parsed, err := uuid.Parse(strings.TrimSpace(*req.StorageLocationID.Value))
			if err != nil || parsed == uuid.Nil {
				details = append(details, httpx.FieldError("storage_location_id", "INVALID_UUID", "storage_location_id must be a valid UUID"))
			} else {
				newStorageLoc = &parsed
			}
		}
	}

	var storageConditionOverride string
	if req.StorageCondition.Set && req.StorageCondition.Value != nil && strings.TrimSpace(*req.StorageCondition.Value) != "" {
		sc := strings.ToUpper(strings.TrimSpace(*req.StorageCondition.Value))
		if !IsValidStorageCondition(sc) {
			details = append(details, httpx.FieldError("storage_condition", "INVALID_STORAGE_CONDITION", "invalid storage_condition"))
		} else if sc != "UNKNOWN" {
			storageConditionOverride = sc
		}
	}

	var (
		setPurchaseDate bool
		newPurchaseDate *time.Time
	)
	if req.PurchaseDate.Set {
		setPurchaseDate = true
		parsed, err := parseOptionalDate(req.PurchaseDate.Value)
		if err != nil {
			details = append(details, httpx.FieldError("purchase_date", "INVALID_DATE", "purchase_date must be YYYY-MM-DD"))
		} else {
			newPurchaseDate = parsed
		}
	}

	var (
		setPackageDate bool
		newPackageDate *time.Time
	)
	if req.PackageDate.Set {
		setPackageDate = true
		parsed, err := parseOptionalDate(req.PackageDate.Value)
		if err != nil {
			details = append(details, httpx.FieldError("package_date", "INVALID_DATE", "package_date must be YYYY-MM-DD"))
		} else {
			newPackageDate = parsed
		}
	}

	var newPackageDateType *string
	if req.PackageDateType.Set {
		if req.PackageDateType.Value == nil || strings.TrimSpace(*req.PackageDateType.Value) == "" {
			v := "UNKNOWN"
			newPackageDateType = &v
		} else {
			v := strings.ToUpper(strings.TrimSpace(*req.PackageDateType.Value))
			if !IsValidPackageDateType(v) {
				details = append(details, httpx.FieldError("package_date_type", "INVALID_PACKAGE_DATE_TYPE", "invalid package_date_type"))
			} else {
				newPackageDateType = &v
			}
		}
	}

	var (
		setOpenedAt bool
		newOpenedAt *time.Time
	)
	if req.OpenedAt.Set {
		setOpenedAt = true
		parsed, err := parseOptionalTime(req.OpenedAt.Value)
		if err != nil {
			details = append(details, httpx.FieldError("opened_at", "INVALID_TIMESTAMP", "opened_at must be ISO 8601 date-time or YYYY-MM-DD"))
		} else {
			newOpenedAt = parsed
		}
	}

	var (
		setNotes bool
		newNotes *string
	)
	if req.Notes.Set {
		setNotes = true
		if req.Notes.Value != nil {
			trimmed := strings.TrimSpace(*req.Notes.Value)
			if len(trimmed) > 1000 {
				details = append(details, httpx.FieldError("notes", "NOTES_TOO_LONG", "notes must not exceed 1000 characters"))
			} else if trimmed != "" {
				newNotes = &trimmed
			}
		}
	}

	if len(details) > 0 {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}

	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var (
			householdID   uuid.UUID
			curFoodProdID *uuid.UUID
			curName       string
			curCatID      uuid.UUID
			curUnitCode   string
			curLocID      *uuid.UUID
			curPurchDate  *time.Time
			curPkgDate    *time.Time
			curPkgType    string
			curOpenedAt   *time.Time
			curNotes      *string
			curStatus     string
			curVersion    int
			hhStatus      string
		)
		if err := tx.QueryRow(ctx, `
			SELECT ii.household_id, ii.food_product_id, ii.name, ii.category_id, ii.unit_code,
			       ii.storage_location_id, ii.purchase_date, ii.package_date, ii.package_date_type,
			       ii.opened_at, ii.notes, ii.status, ii.version, h.status
			FROM inventory_items ii
			JOIN households h ON h.id = ii.household_id
			WHERE ii.id = $1
			FOR UPDATE OF ii
		`, itemID).Scan(
			&householdID, &curFoodProdID, &curName, &curCatID, &curUnitCode,
			&curLocID, &curPurchDate, &curPkgDate, &curPkgType,
			&curOpenedAt, &curNotes, &curStatus, &curVersion, &hhStatus,
		); err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("INVENTORY_ITEM_NOT_FOUND", "Inventory item not found.")
			}
			return httpx.InternalError(fmt.Errorf("lock inventory item: %w", err))
		}

		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}
		if hhStatus != households.HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Archived households are read-only.")
		}
		if curStatus == StatusArchived {
			return httpx.Conflict("ITEM_ARCHIVED", "Archived inventory items must be restored before editing.")
		}
		if req.ExpectedVersion != nil && *req.ExpectedVersion != curVersion {
			return httpx.Conflict("VERSION_CONFLICT", "Inventory item was modified by another request. Refresh and retry.")
		}

		finalFoodProd := curFoodProdID
		if setFoodProduct {
			finalFoodProd = newFoodProdID
		}
		finalName := curName
		if newName != nil {
			finalName = *newName
		}
		finalCatID := curCatID
		if newCatID != nil {
			finalCatID = *newCatID
		}
		finalLocID := curLocID
		if setStorageLoc {
			finalLocID = newStorageLoc
		}
		finalPurchDate := curPurchDate
		if setPurchaseDate {
			finalPurchDate = newPurchaseDate
		}
		finalPkgDate := curPkgDate
		if setPackageDate {
			finalPkgDate = newPackageDate
		}
		finalPkgType := curPkgType
		if newPackageDateType != nil {
			finalPkgType = *newPackageDateType
		}
		finalOpenedAt := curOpenedAt
		if setOpenedAt {
			finalOpenedAt = newOpenedAt
		}
		finalNotes := curNotes
		if setNotes {
			finalNotes = newNotes
		}

		if err := validateCatalogRefsTx(ctx, tx, finalCatID, curUnitCode, finalFoodProd); err != nil {
			return err
		}
		if finalLocID != nil {
			var archivedAt *time.Time
			err := tx.QueryRow(ctx, `
				SELECT archived_at
				FROM storage_locations
				WHERE id = $1 AND household_id = $2
			`, *finalLocID, householdID).Scan(&archivedAt)
			if err != nil {
				if errors.Is(err, pgx.ErrNoRows) {
					return httpx.UnprocessableEntity("VALIDATION_ERROR", "Invalid storage location.",
						httpx.FieldError("storage_location_id", "STORAGE_LOCATION_NOT_FOUND", "storage location does not belong to this household"))
				}
				return httpx.InternalError(fmt.Errorf("validate storage location on update: %w", err))
			}
			if archivedAt != nil && (curLocID == nil || *curLocID != *finalLocID) {
				return httpx.Conflict("STORAGE_LOCATION_ARCHIVED", "Selected storage location is archived.")
			}
		}

		if _, err := tx.Exec(ctx, `
			UPDATE inventory_items
			SET food_product_id = $2,
			    name = $3,
			    category_id = $4,
			    storage_location_id = $5,
			    purchase_date = $6,
			    package_date = $7,
			    package_date_type = $8,
			    opened_at = $9,
			    notes = $10,
			    version = version + 1
			WHERE id = $1
		`, itemID, finalFoodProd, finalName, finalCatID, finalLocID,
			finalPurchDate, finalPkgDate, finalPkgType, finalOpenedAt, finalNotes); err != nil {
			return httpx.InternalError(fmt.Errorf("update inventory item: %w", err))
		}

		if err := activity.RecordTx(ctx, tx, householdID, userID, "INVENTORY_ITEM_UPDATED", "INVENTORY_ITEM", itemID, map[string]any{
			"name":    finalName,
			"version": curVersion + 1,
		}); err != nil {
			return httpx.InternalError(err)
		}

		shouldReeval := newName != nil || newCatID != nil || setFoodProduct || setStorageLoc ||
			req.StorageCondition.Set || setPurchaseDate || setPackageDate || newPackageDateType != nil || setOpenedAt
		if shouldReeval && s.evaluator != nil {
			override := ""
			if finalLocID == nil {
				override = storageConditionOverride
			}
			if _, evalErr := s.evaluator.EvaluateItemTx(ctx, tx, householdID, itemID, override); evalErr != nil {
				return evalErr
			}
		}

		loaded, loadErr := loadItemByIDTx(ctx, tx, itemID)
		if loadErr != nil {
			return loadErr
		}
		updated = loaded
		return nil
	})
	if err != nil {
		return nil, err
	}
	return updated, nil
}

// Archive transitions an inventory item to ARCHIVED while preserving ledger and evaluation history.
func (s *Service) Archive(ctx context.Context, userID, itemID uuid.UUID) error {
	return db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var (
			householdID uuid.UUID
			name        string
			status      string
			hhStatus    string
		)
		if err := tx.QueryRow(ctx, `
			SELECT ii.household_id, ii.name, ii.status, h.status
			FROM inventory_items ii
			JOIN households h ON h.id = ii.household_id
			WHERE ii.id = $1
			FOR UPDATE OF ii
		`, itemID).Scan(&householdID, &name, &status, &hhStatus); err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("INVENTORY_ITEM_NOT_FOUND", "Inventory item not found.")
			}
			return httpx.InternalError(fmt.Errorf("lock item for archive: %w", err))
		}

		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}
		if hhStatus != households.HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Archived households are read-only.")
		}
		if status == StatusArchived {
			return nil
		}

		if _, err := tx.Exec(ctx, `
			UPDATE inventory_items
			SET status = 'ARCHIVED', archived_at = now(), version = version + 1
			WHERE id = $1
		`, itemID); err != nil {
			return httpx.InternalError(fmt.Errorf("archive inventory item: %w", err))
		}

		if err := activity.RecordTx(ctx, tx, householdID, userID, "INVENTORY_ITEM_ARCHIVED", "INVENTORY_ITEM", itemID, map[string]any{
			"name": name,
		}); err != nil {
			return httpx.InternalError(err)
		}
		return nil
	})
}

// Restore restores an ARCHIVED inventory item back to ACTIVE (quantity > 0) or DEPLETED (quantity == 0).
func (s *Service) Restore(ctx context.Context, userID, itemID uuid.UUID) (*InventoryItem, error) {
	var restored *InventoryItem
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var (
			householdID uuid.UUID
			name        string
			status      string
			quantity    float64
			hhStatus    string
		)
		if err := tx.QueryRow(ctx, `
			SELECT ii.household_id, ii.name, ii.status, ii.quantity::float8, h.status
			FROM inventory_items ii
			JOIN households h ON h.id = ii.household_id
			WHERE ii.id = $1
			FOR UPDATE OF ii
		`, itemID).Scan(&householdID, &name, &status, &quantity, &hhStatus); err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("INVENTORY_ITEM_NOT_FOUND", "Inventory item not found.")
			}
			return httpx.InternalError(fmt.Errorf("lock item for restore: %w", err))
		}

		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}
		if hhStatus != households.HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Archived households are read-only.")
		}
		if status != StatusArchived {
			return httpx.Conflict("ITEM_NOT_ARCHIVED", "Only archived inventory items can be restored.")
		}

		nextStatus := StatusDepleted
		if quantity > 0 {
			nextStatus = StatusActive
		}

		if _, err := tx.Exec(ctx, `
			UPDATE inventory_items
			SET status = $2, archived_at = NULL, version = version + 1
			WHERE id = $1
		`, itemID, nextStatus); err != nil {
			return httpx.InternalError(fmt.Errorf("restore inventory item: %w", err))
		}

		if err := activity.RecordTx(ctx, tx, householdID, userID, "INVENTORY_ITEM_RESTORED", "INVENTORY_ITEM", itemID, map[string]any{
			"name":   name,
			"status": nextStatus,
		}); err != nil {
			return httpx.InternalError(err)
		}

		loaded, loadErr := loadItemByIDTx(ctx, tx, itemID)
		if loadErr != nil {
			return loadErr
		}
		restored = loaded
		return nil
	})
	if err != nil {
		return nil, err
	}
	return restored, nil
}

// RecordConsumption atomically decrements item quantity and appends a CONSUMED ledger row.
func (s *Service) RecordConsumption(
	ctx context.Context,
	userID, itemID uuid.UUID,
	idempotencyHeader string,
	req CreateConsumptionRequest,
) (*StockMutationResult, bool, error) {
	idempotencyKey, generatedKey, err := resolveIdempotencyKey(idempotencyHeader, req.IdempotencyKey)
	if err != nil {
		return nil, false, err
	}

	qty := roundQty(req.Quantity)
	unit := strings.TrimSpace(req.Unit)
	var details []httpx.ErrorDetail
	if math.IsNaN(qty) || math.IsInf(qty, 0) || qty <= 0 {
		details = append(details, httpx.FieldError("quantity", "INVALID_QUANTITY", "quantity must be greater than 0"))
	}
	if unit == "" {
		details = append(details, httpx.FieldError("unit", "INVALID_UNIT", "unit is required"))
	}
	if req.ExpectedVersion != nil && *req.ExpectedVersion < 1 {
		details = append(details, httpx.FieldError("expected_version", "INVALID_VERSION", "expected_version must be >= 1"))
	}
	occurredAt, err := parseOptionalTime(req.ConsumedAt)
	if err != nil {
		details = append(details, httpx.FieldError("consumed_at", "INVALID_TIMESTAMP", "consumed_at must be ISO 8601 date-time"))
	}
	var notes *string
	if req.Notes != nil {
		trimmed := strings.TrimSpace(*req.Notes)
		if len(trimmed) > 500 {
			details = append(details, httpx.FieldError("notes", "NOTES_TOO_LONG", "notes must not exceed 500 characters"))
		} else if trimmed != "" {
			notes = &trimmed
		}
	}
	if len(details) > 0 {
		return nil, false, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}

	ts := time.Now().UTC()
	if occurredAt != nil {
		ts = occurredAt.UTC()
	}

	return s.applyStockMutation(ctx, userID, itemID, stockMutationParams{
		TxType:          TxConsumed,
		SignedDelta:     -qty,
		RequestUnit:     unit,
		ExpectedVersion: req.ExpectedVersion,
		IdempotencyKey:  idempotencyKey,
		GeneratedKey:    generatedKey,
		Notes:           notes,
		OccurredAt:      ts,
		ActivityType:    "INVENTORY_CONSUMED",
	})
}

// RecordWaste atomically decrements item quantity and appends a WASTED ledger row.
func (s *Service) RecordWaste(
	ctx context.Context,
	userID, itemID uuid.UUID,
	idempotencyHeader string,
	req CreateWasteRequest,
) (*StockMutationResult, bool, error) {
	idempotencyKey, generatedKey, err := resolveIdempotencyKey(idempotencyHeader, req.IdempotencyKey)
	if err != nil {
		return nil, false, err
	}

	qty := roundQty(req.Quantity)
	unit := strings.TrimSpace(req.Unit)
	reason := strings.ToUpper(strings.TrimSpace(req.Reason))
	var details []httpx.ErrorDetail
	if math.IsNaN(qty) || math.IsInf(qty, 0) || qty <= 0 {
		details = append(details, httpx.FieldError("quantity", "INVALID_QUANTITY", "quantity must be greater than 0"))
	}
	if unit == "" {
		details = append(details, httpx.FieldError("unit", "INVALID_UNIT", "unit is required"))
	}
	if !IsValidWasteReason(reason) {
		details = append(details, httpx.FieldError("reason", "INVALID_WASTE_REASON", "must be EXPIRED, QUALITY_DETERIORATION, LEFTOVER, DAMAGED, OTHER, or UNKNOWN"))
	}
	if req.ExpectedVersion != nil && *req.ExpectedVersion < 1 {
		details = append(details, httpx.FieldError("expected_version", "INVALID_VERSION", "expected_version must be >= 1"))
	}
	occurredAt, err := parseOptionalTime(req.WastedAt)
	if err != nil {
		details = append(details, httpx.FieldError("wasted_at", "INVALID_TIMESTAMP", "wasted_at must be ISO 8601 date-time"))
	}
	var notes *string
	if req.Notes != nil {
		trimmed := strings.TrimSpace(*req.Notes)
		if len(trimmed) > 500 {
			details = append(details, httpx.FieldError("notes", "NOTES_TOO_LONG", "notes must not exceed 500 characters"))
		} else if trimmed != "" {
			notes = &trimmed
		}
	}
	if len(details) > 0 {
		return nil, false, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}

	ts := time.Now().UTC()
	if occurredAt != nil {
		ts = occurredAt.UTC()
	}

	return s.applyStockMutation(ctx, userID, itemID, stockMutationParams{
		TxType:          TxWasted,
		SignedDelta:     -qty,
		RequestUnit:     unit,
		Reason:          &reason,
		ExpectedVersion: req.ExpectedVersion,
		IdempotencyKey:  idempotencyKey,
		GeneratedKey:    generatedKey,
		Notes:           notes,
		OccurredAt:      ts,
		ActivityType:    "INVENTORY_WASTED",
	})
}

// AdjustStock atomically applies a RESTOCKED or ADJUSTED mutation with optimistic concurrency and idempotency.
func (s *Service) AdjustStock(
	ctx context.Context,
	userID, itemID uuid.UUID,
	idempotencyHeader string,
	req CreateAdjustmentRequest,
) (*StockMutationResult, bool, error) {
	idempotencyKey, generatedKey, err := resolveIdempotencyKey(idempotencyHeader, req.IdempotencyKey)
	if err != nil {
		return nil, false, err
	}

	txType := strings.ToUpper(strings.TrimSpace(req.TransactionType))
	delta := roundQty(req.QuantityDelta)
	var details []httpx.ErrorDetail
	if txType != TxAdjusted && txType != TxRestocked {
		details = append(details, httpx.FieldError("transaction_type", "INVALID_TRANSACTION_TYPE", "must be ADJUSTED or RESTOCKED"))
	}
	if math.IsNaN(delta) || math.IsInf(delta, 0) || delta == 0 {
		details = append(details, httpx.FieldError("quantity_delta", "INVALID_DELTA", "quantity_delta must be non-zero"))
	}
	if txType == TxRestocked && delta <= 0 {
		details = append(details, httpx.FieldError("quantity_delta", "INVALID_RESTOCK_DELTA", "RESTOCKED requires quantity_delta > 0"))
	}
	if req.ExpectedVersion < 1 {
		details = append(details, httpx.FieldError("expected_version", "INVALID_VERSION", "expected_version must be >= 1"))
	}

	var reason *string
	if req.Reason != nil {
		trimmed := strings.TrimSpace(*req.Reason)
		if len(trimmed) > 200 {
			details = append(details, httpx.FieldError("reason", "REASON_TOO_LONG", "reason must not exceed 200 characters"))
		} else if trimmed != "" {
			reason = &trimmed
		}
	}
	var notes *string
	if req.Notes != nil {
		trimmed := strings.TrimSpace(*req.Notes)
		if len(trimmed) > 500 {
			details = append(details, httpx.FieldError("notes", "NOTES_TOO_LONG", "notes must not exceed 500 characters"))
		} else if trimmed != "" {
			notes = &trimmed
		}
	}
	if len(details) > 0 {
		return nil, false, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}

	reqUnit := ""
	if req.Unit != nil {
		reqUnit = strings.TrimSpace(*req.Unit)
	}
	expVer := req.ExpectedVersion
	actType := "INVENTORY_ADJUSTED"
	if txType == TxRestocked {
		actType = "INVENTORY_RESTOCKED"
	}

	return s.applyStockMutation(ctx, userID, itemID, stockMutationParams{
		TxType:          txType,
		SignedDelta:     delta,
		RequestUnit:     reqUnit,
		Reason:          reason,
		ExpectedVersion: &expVer,
		IdempotencyKey:  idempotencyKey,
		GeneratedKey:    generatedKey,
		Notes:           notes,
		OccurredAt:      time.Now().UTC(),
		ActivityType:    actType,
	})
}

type stockMutationParams struct {
	TxType          string
	SignedDelta     float64
	RequestUnit     string
	Reason          *string
	ExpectedVersion *int
	IdempotencyKey  string
	GeneratedKey    bool
	Notes           *string
	OccurredAt      time.Time
	ActivityType    string
}

func (s *Service) applyStockMutation(
	ctx context.Context,
	userID, itemID uuid.UUID,
	p stockMutationParams,
) (*StockMutationResult, bool, error) {
	var (
		result   *StockMutationResult
		replayed bool
	)

	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var (
			householdID uuid.UUID
			itemName    string
			unitCode    string
			beforeQty   float64
			status      string
			version     int
			hhStatus    string
		)
		if err := tx.QueryRow(ctx, `
			SELECT ii.household_id, ii.name, ii.unit_code, ii.quantity::float8, ii.status, ii.version, h.status
			FROM inventory_items ii
			JOIN households h ON h.id = ii.household_id
			WHERE ii.id = $1
			FOR UPDATE OF ii
		`, itemID).Scan(&householdID, &itemName, &unitCode, &beforeQty, &status, &version, &hhStatus); err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("INVENTORY_ITEM_NOT_FOUND", "Inventory item not found.")
			}
			return httpx.InternalError(fmt.Errorf("lock inventory item for mutation: %w", err))
		}

		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}
		if hhStatus != households.HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Archived households are read-only.")
		}

		// Idempotency replay check before version/stock checks.
		if !p.GeneratedKey {
			existingTx, found, err := loadTransactionByIdempotencyKeyTx(ctx, tx, householdID, p.IdempotencyKey)
			if err != nil {
				return err
			}
			if found {
				if existingTx.InventoryItemID != itemID || existingTx.TransactionType != p.TxType {
					return httpx.Conflict("IDEMPOTENCY_KEY_CONFLICT", "Idempotency key was already used for a different inventory operation.")
				}
				item, loadErr := loadItemByIDTx(ctx, tx, itemID)
				if loadErr != nil {
					return loadErr
				}
				result = &StockMutationResult{Item: *item, Transaction: *existingTx}
				replayed = true
				return nil
			}
		}

		if status == StatusArchived {
			return httpx.Conflict("ITEM_ARCHIVED", "Archived inventory items cannot be mutated.")
		}
		if p.ExpectedVersion != nil && *p.ExpectedVersion != version {
			return httpx.Conflict("VERSION_CONFLICT", "Inventory item was modified by another request. Refresh and retry.")
		}

		delta := p.SignedDelta
		if p.RequestUnit != "" && p.RequestUnit != unitCode {
			converted, err := convertUnitDeltaTx(ctx, tx, delta, p.RequestUnit, unitCode)
			if err != nil {
				return err
			}
			delta = roundQty(converted)
			if delta == 0 {
				return httpx.UnprocessableEntity("VALIDATION_ERROR", "Converted quantity delta is zero.",
					httpx.FieldError("quantity", "INVALID_QUANTITY", "quantity is too small after unit conversion"))
			}
		}

		afterQty := roundQty(beforeQty + delta)
		if afterQty < 0 {
			return httpx.Conflict("INSUFFICIENT_STOCK", fmt.Sprintf("Cannot deduct %.3g %s when only %.3g %s remain.", math.Abs(delta), unitCode, beforeQty, unitCode))
		}

		nextStatus := StatusDepleted
		if afterQty > 0 {
			nextStatus = StatusActive
		}

		if _, err := tx.Exec(ctx, `
			UPDATE inventory_items
			SET quantity = $2, status = $3, version = version + 1
			WHERE id = $1
		`, itemID, afterQty, nextStatus); err != nil {
			return httpx.InternalError(fmt.Errorf("update inventory quantity: %w", err))
		}

		txMeta := map[string]any{
			"unit":        unitCode,
			"occurred_at": p.OccurredAt.UTC().Format(time.RFC3339),
		}
		if p.RequestUnit != "" && p.RequestUnit != unitCode {
			txMeta["requested_unit"] = p.RequestUnit
			txMeta["requested_delta"] = p.SignedDelta
		}
		if p.Notes != nil {
			txMeta["notes"] = *p.Notes
		}
		rawMeta, _ := json.Marshal(txMeta)

		var txID uuid.UUID
		var createdAt time.Time
		if err := tx.QueryRow(ctx, `
			INSERT INTO inventory_transactions (
				household_id, inventory_item_id, transaction_type,
				quantity_delta, quantity_before, quantity_after,
				reason, metadata, actor_user_id, idempotency_key
			)
			VALUES ($1, $2, $3, $4, $5, $6, $7, $8::jsonb, $9, $10)
			RETURNING id, created_at
		`, householdID, itemID, p.TxType, delta, beforeQty, afterQty, p.Reason, string(rawMeta), userID, p.IdempotencyKey).Scan(&txID, &createdAt); err != nil {
			return httpx.InternalError(fmt.Errorf("insert inventory transaction: %w", err))
		}

		if err := activity.RecordTx(ctx, tx, householdID, userID, p.ActivityType, "INVENTORY_ITEM", itemID, map[string]any{
			"item_name":       itemName,
			"transaction_id":  txID.String(),
			"quantity_delta":  delta,
			"quantity_before": beforeQty,
			"quantity_after":  afterQty,
			"unit":            unitCode,
		}); err != nil {
			return httpx.InternalError(err)
		}

		item, loadErr := loadItemByIDTx(ctx, tx, itemID)
		if loadErr != nil {
			return loadErr
		}
		idem := p.IdempotencyKey
		result = &StockMutationResult{
			Item: *item,
			Transaction: InventoryTransaction{
				ID:              txID,
				HouseholdID:     householdID,
				InventoryItemID: itemID,
				ItemName:        &itemName,
				TransactionType: p.TxType,
				QuantityDelta:   delta,
				QuantityBefore:  beforeQty,
				QuantityAfter:   afterQty,
				Unit:            unitCode,
				Reason:          p.Reason,
				Notes:           p.Notes,
				ActorUserID:     userID,
				IdempotencyKey:  &idem,
				OccurredAt:      p.OccurredAt.UTC(),
				Metadata:        txMeta,
				CreatedAt:       createdAt.UTC(),
			},
		}
		return nil
	})
	if err != nil {
		return nil, false, err
	}
	return result, replayed, nil
}

// ListItemTransactions returns paginated append-only ledger rows for a single inventory item.
func (s *Service) ListItemTransactions(
	ctx context.Context,
	userID, itemID uuid.UUID,
	txTypeFilter, order string,
	page httpx.PaginationParams,
) ([]InventoryTransaction, int, error) {
	txType := strings.ToUpper(strings.TrimSpace(txTypeFilter))
	if txType != "" && !IsValidTransactionType(txType) {
		return nil, 0, httpx.BadRequest("INVALID_TRANSACTION_TYPE", "Invalid transaction_type.",
			httpx.FieldError("transaction_type", "INVALID_TRANSACTION_TYPE", "must be INITIAL_STOCK, CONSUMED, WASTED, ADJUSTED, or RESTOCKED"))
	}
	dir := "DESC"
	if strings.EqualFold(strings.TrimSpace(order), "asc") {
		dir = "ASC"
	}

	var total int
	items := make([]InventoryTransaction, 0)
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var householdID uuid.UUID
		if err := tx.QueryRow(ctx, `SELECT household_id FROM inventory_items WHERE id = $1`, itemID).Scan(&householdID); err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("INVENTORY_ITEM_NOT_FOUND", "Inventory item not found.")
			}
			return httpx.InternalError(fmt.Errorf("lookup inventory item household: %w", err))
		}
		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}

		if err := tx.QueryRow(ctx, `
			SELECT COUNT(*)
			FROM inventory_transactions
			WHERE inventory_item_id = $1
			  AND ($2 = '' OR transaction_type = $2)
		`, itemID, txType).Scan(&total); err != nil {
			return httpx.InternalError(fmt.Errorf("count item transactions: %w", err))
		}

		query := fmt.Sprintf(`
			SELECT t.id, t.household_id, t.inventory_item_id, ii.name,
			       t.transaction_type, t.quantity_delta::float8, t.quantity_before::float8, t.quantity_after::float8,
			       ii.unit_code, t.reason, t.metadata, t.actor_user_id, t.idempotency_key, t.created_at
			FROM inventory_transactions t
			JOIN inventory_items ii ON ii.id = t.inventory_item_id
			WHERE t.inventory_item_id = $1
			  AND ($2 = '' OR t.transaction_type = $2)
			ORDER BY t.created_at %s, t.id %s
			LIMIT $3 OFFSET $4
		`, dir, dir)

		rows, err := tx.Query(ctx, query, itemID, txType, page.Limit, page.Offset())
		if err != nil {
			return httpx.InternalError(fmt.Errorf("list item transactions: %w", err))
		}
		defer rows.Close()

		for rows.Next() {
			row, scanErr := scanTransactionRow(rows)
			if scanErr != nil {
				return httpx.InternalError(fmt.Errorf("scan item transaction: %w", scanErr))
			}
			items = append(items, *row)
		}
		return rows.Err()
	})
	if err != nil {
		return nil, 0, err
	}
	return items, total, nil
}

// ListHistory queries household-wide consumption (`CONSUMED`) or waste (`WASTED`) ledger history.
func (s *Service) ListHistory(
	ctx context.Context,
	userID, householdID uuid.UUID,
	txType string,
	filter ListHistoryFilter,
	page httpx.PaginationParams,
) ([]InventoryTransaction, int, error) {
	reasonFilter := strings.ToUpper(strings.TrimSpace(filter.Reason))
	if reasonFilter != "" && !IsValidWasteReason(reasonFilter) {
		return nil, 0, httpx.BadRequest("INVALID_WASTE_REASON", "Invalid waste reason.",
			httpx.FieldError("reason", "INVALID_WASTE_REASON", "invalid waste reason"))
	}

	orderClause, err := historyOrderClause(filter.Sort, filter.Order)
	if err != nil {
		return nil, 0, err
	}

	var itemParam, actorParam, startParam, endParam any
	if filter.InventoryItemID != nil && *filter.InventoryItemID != uuid.Nil {
		itemParam = *filter.InventoryItemID
	}
	if filter.ActorUserID != nil && *filter.ActorUserID != uuid.Nil {
		actorParam = *filter.ActorUserID
	}
	if filter.StartDate != nil {
		startParam = *filter.StartDate
	}
	if filter.EndDate != nil {
		endParam = filter.EndDate.Add(24 * time.Hour)
	}

	var total int
	items := make([]InventoryTransaction, 0)
	err = db.WithUserHouseholdTx(ctx, s.pool, userID, householdID, func(tx pgx.Tx) error {
		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}

		if err := tx.QueryRow(ctx, `
			SELECT COUNT(*)
			FROM inventory_transactions t
			WHERE t.household_id = $1
			  AND t.transaction_type = $2
			  AND ($3 = '' OR t.reason = $3)
			  AND ($4::uuid IS NULL OR t.inventory_item_id = $4::uuid)
			  AND ($5::uuid IS NULL OR t.actor_user_id = $5::uuid)
			  AND ($6::timestamptz IS NULL OR t.created_at >= $6::timestamptz)
			  AND ($7::timestamptz IS NULL OR t.created_at < $7::timestamptz)
		`, householdID, txType, reasonFilter, itemParam, actorParam, startParam, endParam).Scan(&total); err != nil {
			return httpx.InternalError(fmt.Errorf("count household history: %w", err))
		}

		query := fmt.Sprintf(`
			SELECT t.id, t.household_id, t.inventory_item_id, ii.name,
			       t.transaction_type, t.quantity_delta::float8, t.quantity_before::float8, t.quantity_after::float8,
			       ii.unit_code, t.reason, t.metadata, t.actor_user_id, t.idempotency_key, t.created_at
			FROM inventory_transactions t
			JOIN inventory_items ii ON ii.id = t.inventory_item_id
			WHERE t.household_id = $1
			  AND t.transaction_type = $2
			  AND ($3 = '' OR t.reason = $3)
			  AND ($4::uuid IS NULL OR t.inventory_item_id = $4::uuid)
			  AND ($5::uuid IS NULL OR t.actor_user_id = $5::uuid)
			  AND ($6::timestamptz IS NULL OR t.created_at >= $6::timestamptz)
			  AND ($7::timestamptz IS NULL OR t.created_at < $7::timestamptz)
			ORDER BY %s
			LIMIT $8 OFFSET $9
		`, orderClause)

		rows, err := tx.Query(ctx, query, householdID, txType, reasonFilter, itemParam, actorParam, startParam, endParam, page.Limit, page.Offset())
		if err != nil {
			return httpx.InternalError(fmt.Errorf("list household history: %w", err))
		}
		defer rows.Close()

		for rows.Next() {
			row, scanErr := scanTransactionRow(rows)
			if scanErr != nil {
				return httpx.InternalError(fmt.Errorf("scan history row: %w", scanErr))
			}
			items = append(items, *row)
		}
		return rows.Err()
	})
	if err != nil {
		return nil, 0, err
	}
	return items, total, nil
}

const baseInventorySelectSQL = `
SELECT ii.id, ii.household_id, ii.food_product_id, ii.name,
       ii.category_id, fc.name AS category_name,
       ii.quantity::float8, ii.unit_code,
       ii.storage_location_id, sl.name AS storage_location_name, sl.storage_type,
       TO_CHAR(ii.purchase_date, 'YYYY-MM-DD') AS purchase_date,
       TO_CHAR(ii.package_date, 'YYYY-MM-DD') AS package_date,
       ii.package_date_type,
       ii.opened_at,
       TO_CHAR(ii.estimated_shelf_life_end, 'YYYY-MM-DD') AS estimated_shelf_life_end,
       ii.notes, ii.status, ii.version, ii.created_by, ii.created_at, ii.updated_at,
       le.id, le.evaluation_status, le.priority, le.date_basis,
       TO_CHAR(le.evaluated_date, 'YYYY-MM-DD') AS evaluated_date,
       le.explanation, le.missing_information, le.shelf_life_rule_id,
       sr.source_name, le.rule_version, le.input_snapshot, le.evaluated_at
FROM inventory_items ii
JOIN food_categories fc ON fc.id = ii.category_id
LEFT JOIN storage_locations sl ON sl.id = ii.storage_location_id
LEFT JOIN LATERAL (
    SELECT ee.id, ee.evaluation_status, ee.priority, ee.date_basis, ee.evaluated_date,
           ee.explanation, ee.missing_information, ee.shelf_life_rule_id, ee.rule_version,
           ee.input_snapshot, ee.evaluated_at
    FROM expiry_evaluations ee
    WHERE ee.inventory_item_id = ii.id
    ORDER BY ee.evaluated_at DESC, ee.created_at DESC
    LIMIT 1
) le ON TRUE
LEFT JOIN shelf_life_rules sr ON sr.id = le.shelf_life_rule_id
`

func loadItemByIDTx(ctx context.Context, tx pgx.Tx, itemID uuid.UUID) (*InventoryItem, error) {
	query := baseInventorySelectSQL + `WHERE ii.id = $1`
	row := tx.QueryRow(ctx, query, itemID)
	item, err := scanInventoryRow(row)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.NotFound("INVENTORY_ITEM_NOT_FOUND", "Inventory item not found.")
		}
		return nil, httpx.InternalError(fmt.Errorf("load inventory item: %w", err))
	}
	return item, nil
}

type rowScanner interface {
	Scan(dest ...any) error
}

func scanInventoryRow(row rowScanner) (*InventoryItem, error) {
	var (
		item             InventoryItem
		storageType      *string
		evalID           *uuid.UUID
		evalStatus       *string
		evalPriority     *string
		evalDateBasis    *string
		evalDate         *string
		evalExplanation  *string
		rawMissingInfo   []byte
		evalRuleID       *uuid.UUID
		evalRuleRef      *string
		evalRuleVer      *int
		rawInputSnapshot []byte
		evalAt           *time.Time
	)

	if err := row.Scan(
		&item.ID, &item.HouseholdID, &item.FoodProductID, &item.Name,
		&item.CategoryID, &item.CategoryName,
		&item.Quantity, &item.Unit,
		&item.StorageLocationID, &item.StorageLocationName, &storageType,
		&item.PurchaseDate, &item.PackageDate, &item.PackageDateType,
		&item.OpenedAt, &item.EstimatedShelfLifeEnd,
		&item.Notes, &item.Status, &item.Version, &item.CreatedBy, &item.CreatedAt, &item.UpdatedAt,
		&evalID, &evalStatus, &evalPriority, &evalDateBasis, &evalDate,
		&evalExplanation, &rawMissingInfo, &evalRuleID, &evalRuleRef, &evalRuleVer, &rawInputSnapshot, &evalAt,
	); err != nil {
		return nil, err
	}

	item.CreatedAt = item.CreatedAt.UTC()
	item.UpdatedAt = item.UpdatedAt.UTC()
	if item.OpenedAt != nil {
		t := item.OpenedAt.UTC()
		item.OpenedAt = &t
	}

	item.StorageCondition = catalog.StorageTypeToCondition(storageType)
	item.Priority = PriorityUnknown

	if evalID != nil && evalStatus != nil && evalPriority != nil && evalDateBasis != nil && evalExplanation != nil && evalAt != nil {
		missing := make([]string, 0)
		if len(rawMissingInfo) > 0 {
			_ = json.Unmarshal(rawMissingInfo, &missing)
		}
		snapshot := map[string]any{}
		if len(rawInputSnapshot) > 0 {
			_ = json.Unmarshal(rawInputSnapshot, &snapshot)
		}
		if item.StorageCondition == "UNKNOWN" {
			if sc, ok := snapshot["storage_condition"].(string); ok && IsValidStorageCondition(sc) {
				item.StorageCondition = sc
			}
		}

		var ruleVerStr *string
		if evalRuleVer != nil {
			s := strconv.Itoa(*evalRuleVer)
			ruleVerStr = &s
		}

		item.Priority = *evalPriority
		item.LatestEvaluation = &EvaluationSummary{
			ID:                 *evalID,
			HouseholdID:        item.HouseholdID,
			InventoryItemID:    item.ID,
			EvaluationStatus:   *evalStatus,
			Priority:           *evalPriority,
			DateBasis:          *evalDateBasis,
			EvaluatedDate:      evalDate,
			Explanation:        *evalExplanation,
			MissingInformation: missing,
			ShelfLifeRuleID:    evalRuleID,
			RuleReference:      evalRuleRef,
			RuleVersion:        ruleVerStr,
			InputSnapshot:      snapshot,
			Disclaimer:         defaultEvaluationDisclaimer,
			EvaluatedAt:        evalAt.UTC(),
		}
	}

	return &item, nil
}

func scanTransactionRow(row rowScanner) (*InventoryTransaction, error) {
	var (
		t       InventoryTransaction
		rawMeta []byte
	)
	if err := row.Scan(
		&t.ID, &t.HouseholdID, &t.InventoryItemID, &t.ItemName,
		&t.TransactionType, &t.QuantityDelta, &t.QuantityBefore, &t.QuantityAfter,
		&t.Unit, &t.Reason, &rawMeta, &t.ActorUserID, &t.IdempotencyKey, &t.CreatedAt,
	); err != nil {
		return nil, err
	}

	t.CreatedAt = t.CreatedAt.UTC()
	t.OccurredAt = t.CreatedAt
	t.Metadata = map[string]any{}
	if len(rawMeta) > 0 {
		_ = json.Unmarshal(rawMeta, &t.Metadata)
	}
	if n, ok := t.Metadata["notes"].(string); ok && strings.TrimSpace(n) != "" {
		t.Notes = &n
	}
	if rawOcc, ok := t.Metadata["occurred_at"].(string); ok {
		if parsed, err := time.Parse(time.RFC3339, rawOcc); err == nil {
			t.OccurredAt = parsed.UTC()
		}
	}
	return &t, nil
}

func loadTransactionByIdempotencyKeyTx(ctx context.Context, tx pgx.Tx, householdID uuid.UUID, key string) (*InventoryTransaction, bool, error) {
	row := tx.QueryRow(ctx, `
		SELECT t.id, t.household_id, t.inventory_item_id, ii.name,
		       t.transaction_type, t.quantity_delta::float8, t.quantity_before::float8, t.quantity_after::float8,
		       ii.unit_code, t.reason, t.metadata, t.actor_user_id, t.idempotency_key, t.created_at
		FROM inventory_transactions t
		JOIN inventory_items ii ON ii.id = t.inventory_item_id
		WHERE t.household_id = $1 AND t.idempotency_key = $2
	`, householdID, key)
	rec, err := scanTransactionRow(row)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, false, nil
		}
		return nil, false, httpx.InternalError(fmt.Errorf("lookup idempotent transaction: %w", err))
	}
	return rec, true, nil
}

func validateCatalogRefsTx(ctx context.Context, tx pgx.Tx, categoryID uuid.UUID, unitCode string, foodProductID *uuid.UUID) error {
	var (
		catExists  bool
		unitExists bool
		prodExists bool
	)
	if err := tx.QueryRow(ctx, `
		SELECT
			EXISTS(SELECT 1 FROM food_categories WHERE id = $1 AND is_active = TRUE),
			EXISTS(SELECT 1 FROM measurement_units WHERE code = $2),
			CASE
				WHEN $3::uuid IS NULL THEN TRUE
				ELSE EXISTS(SELECT 1 FROM food_products WHERE id = $3::uuid AND status = 'ACTIVE')
			END
	`, categoryID, unitCode, foodProductID).Scan(&catExists, &unitExists, &prodExists); err != nil {
		return httpx.InternalError(fmt.Errorf("validate catalog references: %w", err))
	}
	if !catExists {
		return httpx.UnprocessableEntity("VALIDATION_ERROR", "Invalid food category.",
			httpx.FieldError("category_id", "CATEGORY_NOT_FOUND", "food category does not exist"))
	}
	if !unitExists {
		return httpx.UnprocessableEntity("VALIDATION_ERROR", "Invalid measurement unit.",
			httpx.FieldError("unit", "UNIT_NOT_FOUND", "measurement unit does not exist"))
	}
	if !prodExists {
		return httpx.UnprocessableEntity("VALIDATION_ERROR", "Invalid food product.",
			httpx.FieldError("food_product_id", "PRODUCT_NOT_FOUND", "food product does not exist"))
	}
	return nil
}

func convertUnitDeltaTx(ctx context.Context, tx pgx.Tx, amount float64, fromCode, toCode string) (float64, error) {
	type unitInfo struct {
		dimension string
		baseCode  *string
		factor    *float64
	}

	rows, err := tx.Query(ctx, `
		SELECT code, dimension, base_unit_code, conversion_factor::float8
		FROM measurement_units
		WHERE code = ANY($1)
	`, []string{fromCode, toCode})
	if err != nil {
		return 0, httpx.InternalError(fmt.Errorf("load measurement units: %w", err))
	}
	defer rows.Close()

	units := make(map[string]unitInfo, 2)
	for rows.Next() {
		var (
			code string
			u    unitInfo
		)
		if err := rows.Scan(&code, &u.dimension, &u.baseCode, &u.factor); err != nil {
			return 0, httpx.InternalError(fmt.Errorf("scan measurement unit: %w", err))
		}
		units[code] = u
	}
	if err := rows.Err(); err != nil {
		return 0, httpx.InternalError(fmt.Errorf("iterate measurement units: %w", err))
	}

	fromU, ok := units[fromCode]
	if !ok {
		return 0, httpx.UnprocessableEntity("VALIDATION_ERROR", "Invalid measurement unit.",
			httpx.FieldError("unit", "UNIT_NOT_FOUND", "measurement unit does not exist"))
	}
	toU, ok := units[toCode]
	if !ok {
		return 0, httpx.UnprocessableEntity("VALIDATION_ERROR", "Invalid measurement unit.",
			httpx.FieldError("unit", "UNIT_NOT_FOUND", "measurement unit does not exist"))
	}
	if fromU.dimension != toU.dimension {
		return 0, httpx.UnprocessableEntity("UNIT_MISMATCH", fmt.Sprintf("Unit %q (%s) is incompatible with item unit %q (%s).", fromCode, fromU.dimension, toCode, toU.dimension),
			httpx.FieldError("unit", "UNIT_MISMATCH", "unit dimension does not match inventory item unit"))
	}

	toBaseFactor := func(code string, u unitInfo) (string, float64) {
		if u.baseCode != nil && u.factor != nil {
			return *u.baseCode, *u.factor
		}
		return code, 1.0
	}
	fromBase, fromFactor := toBaseFactor(fromCode, fromU)
	toBase, toFactor := toBaseFactor(toCode, toU)
	if fromBase != toBase || toFactor == 0 {
		return 0, httpx.UnprocessableEntity("UNIT_MISMATCH", fmt.Sprintf("Cannot convert unit %q to %q.", fromCode, toCode),
			httpx.FieldError("unit", "UNIT_MISMATCH", "units are not convertible"))
	}

	return amount * (fromFactor / toFactor), nil
}

func inventoryOrderClause(sortField, order string) (string, error) {
	sf := strings.ToLower(strings.TrimSpace(sortField))
	if sf == "" {
		sf = "created_at"
	}
	dir := "DESC"
	if strings.EqualFold(strings.TrimSpace(order), "asc") {
		dir = "ASC"
	} else if strings.TrimSpace(order) != "" && !strings.EqualFold(strings.TrimSpace(order), "desc") {
		return "", httpx.BadRequest("INVALID_ORDER", "order must be asc or desc",
			httpx.FieldError("order", "INVALID_ORDER", "must be asc or desc"))
	}

	switch sf {
	case "created_at":
		return fmt.Sprintf("ii.created_at %s, ii.id %s", dir, dir), nil
	case "updated_at":
		return fmt.Sprintf("ii.updated_at %s, ii.id %s", dir, dir), nil
	case "name":
		return fmt.Sprintf("LOWER(ii.name) %s, ii.id %s", dir, dir), nil
	case "quantity":
		return fmt.Sprintf("ii.quantity %s, ii.id %s", dir, dir), nil
	case "package_date":
		return fmt.Sprintf("ii.package_date %s NULLS LAST, ii.id %s", dir, dir), nil
	case "evaluated_date":
		return fmt.Sprintf("le.evaluated_date %s NULLS LAST, ii.id %s", dir, dir), nil
	case "priority":
		priorityRank := `CASE COALESCE(le.priority, 'UNKNOWN')
			WHEN 'URGENT_ATTENTION' THEN 1
			WHEN 'CONSUME_SOON' THEN 2
			WHEN 'NORMAL' THEN 3
			ELSE 4
		END`
		return fmt.Sprintf("%s %s, ii.updated_at DESC, ii.id %s", priorityRank, dir, dir), nil
	default:
		return "", httpx.BadRequest("INVALID_SORT", "Unsupported inventory sort field.",
			httpx.FieldError("sort", "INVALID_SORT", "unsupported sort field"))
	}
}

func historyOrderClause(sortField, order string) (string, error) {
	sf := strings.ToLower(strings.TrimSpace(sortField))
	if sf == "" {
		sf = "created_at"
	}
	dir := "DESC"
	if strings.EqualFold(strings.TrimSpace(order), "asc") {
		dir = "ASC"
	}
	switch sf {
	case "created_at", "occurred_at":
		return fmt.Sprintf("t.created_at %s, t.id %s", dir, dir), nil
	case "quantity_delta":
		return fmt.Sprintf("ABS(t.quantity_delta) %s, t.created_at DESC, t.id %s", dir, dir), nil
	default:
		return "", httpx.BadRequest("INVALID_SORT", "Unsupported history sort field.",
			httpx.FieldError("sort", "INVALID_SORT", "must be created_at, occurred_at, or quantity_delta"))
	}
}

func resolveIdempotencyKey(headerKey string, bodyKey *string) (string, bool, error) {
	hk := strings.TrimSpace(headerKey)
	bk := ""
	if bodyKey != nil {
		bk = strings.TrimSpace(*bodyKey)
	}
	if hk != "" && bk != "" && hk != bk {
		return "", false, httpx.BadRequest("IDEMPOTENCY_KEY_MISMATCH", "Idempotency-Key header and body idempotency_key must match.")
	}
	key := hk
	if key == "" {
		key = bk
	}
	if key == "" {
		return uuid.NewString(), true, nil
	}
	if len(key) < 8 || len(key) > 128 {
		return "", false, httpx.UnprocessableEntity("VALIDATION_ERROR", "Invalid idempotency key.",
			httpx.FieldError("idempotency_key", "INVALID_IDEMPOTENCY_KEY", "idempotency_key must be between 8 and 128 characters"))
	}
	return key, false, nil
}

func parseOptionalDate(raw *string) (*time.Time, error) {
	if raw == nil || strings.TrimSpace(*raw) == "" {
		return nil, nil
	}
	t, err := time.Parse("2006-01-02", strings.TrimSpace(*raw))
	if err != nil {
		return nil, err
	}
	d := time.Date(t.Year(), t.Month(), t.Day(), 0, 0, 0, 0, time.UTC)
	return &d, nil
}

func parseOptionalTime(raw *string) (*time.Time, error) {
	if raw == nil || strings.TrimSpace(*raw) == "" {
		return nil, nil
	}
	s := strings.TrimSpace(*raw)
	if t, err := time.Parse(time.RFC3339Nano, s); err == nil {
		u := t.UTC()
		return &u, nil
	}
	if t, err := time.Parse("2006-01-02", s); err == nil {
		u := time.Date(t.Year(), t.Month(), t.Day(), 0, 0, 0, 0, time.UTC)
		return &u, nil
	}
	return nil, errors.New("invalid timestamp")
}

func roundQty(v float64) float64 {
	return math.Round(v*1000) / 1000
}
