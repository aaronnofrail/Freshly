package catalog

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/freshly/api/internal/activity"
	"github.com/freshly/api/internal/db"
	"github.com/freshly/api/internal/households"
	"github.com/freshly/api/internal/httpx"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// Service provides global catalog queries and household storage location management.
type Service struct {
	pool *pgxpool.Pool
}

// NewService constructs a catalog Service.
func NewService(pool *pgxpool.Pool) (*Service, error) {
	if pool == nil {
		return nil, errors.New("catalog service requires database pool")
	}
	return &Service{pool: pool}, nil
}

// ListCategories returns active food categories optionally filtered by search and parent_id.
func (s *Service) ListCategories(ctx context.Context, search string, parentID *uuid.UUID) ([]FoodCategory, error) {
	search = strings.TrimSpace(search)
	var parentFilter any
	if parentID != nil && *parentID != uuid.Nil {
		parentFilter = *parentID
	}

	rows, err := s.pool.Query(ctx, `
		SELECT id, parent_id, slug, name, display_order
		FROM food_categories
		WHERE is_active = TRUE
		  AND ($1 = '' OR name ILIKE '%' || $1 || '%' OR slug ILIKE '%' || $1 || '%')
		  AND ($2::uuid IS NULL OR parent_id = $2::uuid)
		ORDER BY display_order ASC, name ASC
	`, search, parentFilter)
	if err != nil {
		return nil, httpx.InternalError(fmt.Errorf("list food categories: %w", err))
	}
	defer rows.Close()

	items := make([]FoodCategory, 0)
	for rows.Next() {
		var cat FoodCategory
		if err := rows.Scan(&cat.ID, &cat.ParentID, &cat.Slug, &cat.Name, &cat.SortOrder); err != nil {
			return nil, httpx.InternalError(fmt.Errorf("scan food category: %w", err))
		}
		items = append(items, cat)
	}
	if err := rows.Err(); err != nil {
		return nil, httpx.InternalError(fmt.Errorf("iterate food categories: %w", err))
	}
	return items, nil
}

// ListUnits returns canonical measurement units optionally filtered by dimension.
func (s *Service) ListUnits(ctx context.Context, dimension string) ([]MeasurementUnit, error) {
	dim := strings.ToUpper(strings.TrimSpace(dimension))
	if dim != "" && !IsValidUnitDimension(dim) {
		return nil, httpx.BadRequest("INVALID_DIMENSION", "Invalid measurement unit dimension.",
			httpx.FieldError("dimension", "INVALID_DIMENSION", "must be MASS, VOLUME, COUNT, or PACKAGE"))
	}

	rows, err := s.pool.Query(ctx, `
		SELECT code, name, dimension
		FROM measurement_units
		WHERE ($1 = '' OR dimension = $1)
		ORDER BY dimension ASC, name ASC
	`, dim)
	if err != nil {
		return nil, httpx.InternalError(fmt.Errorf("list measurement units: %w", err))
	}
	defer rows.Close()

	items := make([]MeasurementUnit, 0)
	for rows.Next() {
		var unit MeasurementUnit
		if err := rows.Scan(&unit.Code, &unit.Name, &unit.Dimension); err != nil {
			return nil, httpx.InternalError(fmt.Errorf("scan measurement unit: %w", err))
		}
		items = append(items, unit)
	}
	if err := rows.Err(); err != nil {
		return nil, httpx.InternalError(fmt.Errorf("iterate measurement units: %w", err))
	}
	return items, nil
}

// ListProducts returns paginated active food products from the global catalog.
func (s *Service) ListProducts(ctx context.Context, search string, categoryID *uuid.UUID, page httpx.PaginationParams) ([]FoodProduct, int, error) {
	search = strings.TrimSpace(search)
	var catFilter any
	if categoryID != nil && *categoryID != uuid.Nil {
		catFilter = *categoryID
	}

	var total int
	if err := s.pool.QueryRow(ctx, `
		SELECT COUNT(*)
		FROM food_products
		WHERE status = 'ACTIVE'
		  AND ($1 = '' OR name ILIKE '%' || $1 || '%' OR COALESCE(brand, '') ILIKE '%' || $1 || '%')
		  AND ($2::uuid IS NULL OR category_id = $2::uuid)
	`, search, catFilter).Scan(&total); err != nil {
		return nil, 0, httpx.InternalError(fmt.Errorf("count food products: %w", err))
	}

	rows, err := s.pool.Query(ctx, `
		SELECT id, category_id, name, brand, description, default_unit_code, metadata, status
		FROM food_products
		WHERE status = 'ACTIVE'
		  AND ($1 = '' OR name ILIKE '%' || $1 || '%' OR COALESCE(brand, '') ILIKE '%' || $1 || '%')
		  AND ($2::uuid IS NULL OR category_id = $2::uuid)
		ORDER BY name ASC
		LIMIT $3 OFFSET $4
	`, search, catFilter, page.Limit, page.Offset())
	if err != nil {
		return nil, 0, httpx.InternalError(fmt.Errorf("list food products: %w", err))
	}
	defer rows.Close()

	items := make([]FoodProduct, 0)
	for rows.Next() {
		var (
			prod    FoodProduct
			rawMeta []byte
		)
		if err := rows.Scan(&prod.ID, &prod.CategoryID, &prod.Name, &prod.Brand, &prod.Description, &prod.DefaultUnitCode, &rawMeta, &prod.Status); err != nil {
			return nil, 0, httpx.InternalError(fmt.Errorf("scan food product: %w", err))
		}
		prod.Metadata = map[string]any{}
		if len(rawMeta) > 0 {
			if err := json.Unmarshal(rawMeta, &prod.Metadata); err != nil {
				prod.Metadata = map[string]any{}
			}
		}
		items = append(items, prod)
	}
	if err := rows.Err(); err != nil {
		return nil, 0, httpx.InternalError(fmt.Errorf("iterate food products: %w", err))
	}
	return items, total, nil
}

// ListStorageLocations lists storage locations for a household where the caller is an active member.
func (s *Service) ListStorageLocations(ctx context.Context, userID, householdID uuid.UUID, includeArchived bool) ([]StorageLocation, error) {
	items := make([]StorageLocation, 0)
	err := db.WithUserHouseholdTx(ctx, s.pool, userID, householdID, func(tx pgx.Tx) error {
		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}

		rows, err := tx.Query(ctx, `
			SELECT id, household_id, name, storage_type, created_at, updated_at, archived_at
			FROM storage_locations
			WHERE household_id = $1
			  AND ($2 OR archived_at IS NULL)
			ORDER BY archived_at NULLS FIRST, created_at ASC, name ASC
		`, householdID, includeArchived)
		if err != nil {
			return httpx.InternalError(fmt.Errorf("list storage locations: %w", err))
		}
		defer rows.Close()

		for rows.Next() {
			var (
				loc    StorageLocation
				dbType string
			)
			if err := rows.Scan(&loc.ID, &loc.HouseholdID, &loc.Name, &dbType, &loc.CreatedAt, &loc.UpdatedAt, &loc.ArchivedAt); err != nil {
				return httpx.InternalError(fmt.Errorf("scan storage location: %w", err))
			}
			loc.StorageType = StorageTypeToAPI(dbType)
			loc.CreatedAt = loc.CreatedAt.UTC()
			loc.UpdatedAt = loc.UpdatedAt.UTC()
			if loc.ArchivedAt != nil {
				t := loc.ArchivedAt.UTC()
				loc.ArchivedAt = &t
			}
			items = append(items, loc)
		}
		if err := rows.Err(); err != nil {
			return httpx.InternalError(fmt.Errorf("iterate storage locations: %w", err))
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return items, nil
}

// CreateStorageLocation creates a storage location in an active household.
func (s *Service) CreateStorageLocation(ctx context.Context, userID, householdID uuid.UUID, req CreateStorageLocationRequest) (*StorageLocation, error) {
	name := strings.TrimSpace(req.Name)
	dbStorageType, ok := NormalizeStorageTypeForDB(req.StorageType)

	var details []httpx.ErrorDetail
	if name == "" || len(name) > 100 {
		details = append(details, httpx.FieldError("name", "INVALID_NAME", "name must be between 1 and 100 characters"))
	}
	if !ok {
		details = append(details, httpx.FieldError("storage_type", "INVALID_STORAGE_TYPE", "must be REFRIGERATOR, FREEZER, PANTRY, CABINET, ROOM_TEMPERATURE, or OTHER"))
	}
	if len(details) > 0 {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}

	var loc StorageLocation
	err := db.WithUserHouseholdTx(ctx, s.pool, userID, householdID, func(tx pgx.Tx) error {
		_, householdStatus, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID)
		if err != nil {
			return err
		}
		if householdStatus != households.HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Archived households are read-only.")
		}

		var dbType string
		if err := tx.QueryRow(ctx, `
			INSERT INTO storage_locations (household_id, name, storage_type)
			VALUES ($1, $2, $3)
			RETURNING id, household_id, name, storage_type, created_at, updated_at, archived_at
		`, householdID, name, dbStorageType).Scan(
			&loc.ID, &loc.HouseholdID, &loc.Name, &dbType, &loc.CreatedAt, &loc.UpdatedAt, &loc.ArchivedAt,
		); err != nil {
			return httpx.InternalError(fmt.Errorf("insert storage location: %w", err))
		}
		loc.StorageType = StorageTypeToAPI(dbType)

		if err := activity.RecordTx(ctx, tx, householdID, userID, "STORAGE_LOCATION_CREATED", "STORAGE_LOCATION", loc.ID, map[string]any{
			"name":         loc.Name,
			"storage_type": loc.StorageType,
		}); err != nil {
			return httpx.InternalError(err)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}

	loc.CreatedAt = loc.CreatedAt.UTC()
	loc.UpdatedAt = loc.UpdatedAt.UTC()
	return &loc, nil
}

// UpdateStorageLocation updates a household storage location's name or storage type.
func (s *Service) UpdateStorageLocation(ctx context.Context, userID, locationID uuid.UUID, req UpdateStorageLocationRequest) (*StorageLocation, error) {
	if req.Name == nil && req.StorageType == nil {
		return nil, httpx.BadRequest("EMPTY_UPDATE", "At least one field must be provided.")
	}

	var details []httpx.ErrorDetail
	var newName *string
	if req.Name != nil {
		trimmed := strings.TrimSpace(*req.Name)
		if trimmed == "" || len(trimmed) > 100 {
			details = append(details, httpx.FieldError("name", "INVALID_NAME", "name must be between 1 and 100 characters"))
		} else {
			newName = &trimmed
		}
	}

	var newDBType *string
	if req.StorageType != nil {
		dbType, ok := NormalizeStorageTypeForDB(*req.StorageType)
		if !ok {
			details = append(details, httpx.FieldError("storage_type", "INVALID_STORAGE_TYPE", "must be REFRIGERATOR, FREEZER, PANTRY, CABINET, ROOM_TEMPERATURE, or OTHER"))
		} else {
			newDBType = &dbType
		}
	}
	if len(details) > 0 {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "The request contains invalid data.", details...)
	}

	var loc StorageLocation
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var (
			currentName   string
			currentDBType string
			householdID   uuid.UUID
			archivedAt    *time.Time
			hhStatus      string
		)
		if err := tx.QueryRow(ctx, `
			SELECT sl.household_id, sl.name, sl.storage_type, sl.archived_at, h.status
			FROM storage_locations sl
			JOIN households h ON h.id = sl.household_id
			WHERE sl.id = $1
			FOR UPDATE OF sl
		`, locationID).Scan(&householdID, &currentName, &currentDBType, &archivedAt, &hhStatus); err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("STORAGE_LOCATION_NOT_FOUND", "Storage location not found.")
			}
			return httpx.InternalError(fmt.Errorf("load storage location: %w", err))
		}

		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}
		if hhStatus != households.HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Archived households are read-only.")
		}
		if archivedAt != nil {
			return httpx.Conflict("STORAGE_LOCATION_ARCHIVED", "Archived storage locations cannot be modified.")
		}

		finalName := currentName
		if newName != nil {
			finalName = *newName
		}
		finalType := currentDBType
		if newDBType != nil {
			finalType = *newDBType
		}

		var dbType string
		if err := tx.QueryRow(ctx, `
			UPDATE storage_locations
			SET name = $2, storage_type = $3
			WHERE id = $1
			RETURNING id, household_id, name, storage_type, created_at, updated_at, archived_at
		`, locationID, finalName, finalType).Scan(
			&loc.ID, &loc.HouseholdID, &loc.Name, &dbType, &loc.CreatedAt, &loc.UpdatedAt, &loc.ArchivedAt,
		); err != nil {
			return httpx.InternalError(fmt.Errorf("update storage location: %w", err))
		}
		loc.StorageType = StorageTypeToAPI(dbType)

		if err := activity.RecordTx(ctx, tx, householdID, userID, "STORAGE_LOCATION_UPDATED", "STORAGE_LOCATION", loc.ID, map[string]any{
			"name":         loc.Name,
			"storage_type": loc.StorageType,
		}); err != nil {
			return httpx.InternalError(err)
		}
		return nil
	})
	if err != nil {
		return nil, err
	}

	loc.CreatedAt = loc.CreatedAt.UTC()
	loc.UpdatedAt = loc.UpdatedAt.UTC()
	return &loc, nil
}

// ArchiveStorageLocation soft-archives a household storage location.
func (s *Service) ArchiveStorageLocation(ctx context.Context, userID, locationID uuid.UUID) error {
	return db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		var (
			householdID uuid.UUID
			name        string
			archivedAt  *time.Time
			hhStatus    string
		)
		if err := tx.QueryRow(ctx, `
			SELECT sl.household_id, sl.name, sl.archived_at, h.status
			FROM storage_locations sl
			JOIN households h ON h.id = sl.household_id
			WHERE sl.id = $1
			FOR UPDATE OF sl
		`, locationID).Scan(&householdID, &name, &archivedAt, &hhStatus); err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return httpx.NotFound("STORAGE_LOCATION_NOT_FOUND", "Storage location not found.")
			}
			return httpx.InternalError(fmt.Errorf("load storage location for archive: %w", err))
		}

		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}
		if hhStatus != households.HouseholdStatusActive {
			return httpx.Conflict("HOUSEHOLD_ARCHIVED", "Archived households are read-only.")
		}
		if archivedAt != nil {
			return nil
		}

		if _, err := tx.Exec(ctx, `
			UPDATE storage_locations
			SET archived_at = now()
			WHERE id = $1
		`, locationID); err != nil {
			return httpx.InternalError(fmt.Errorf("archive storage location: %w", err))
		}

		if err := activity.RecordTx(ctx, tx, householdID, userID, "STORAGE_LOCATION_ARCHIVED", "STORAGE_LOCATION", locationID, map[string]any{
			"name": name,
		}); err != nil {
			return httpx.InternalError(err)
		}
		return nil
	})
}
