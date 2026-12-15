package scans

import (
	"context"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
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
	pool       *pgxpool.Pool
	storageDir string
	inventory  *inventory.Service
}

func NewService(pool *pgxpool.Pool, storageDir string, inventoryService *inventory.Service) (*Service, error) {
	if pool == nil {
		return nil, errors.New("scans service requires database pool")
	}
	if inventoryService == nil {
		return nil, errors.New("scans service requires inventory service")
	}
	return &Service{pool: pool, storageDir: storageDir, inventory: inventoryService}, nil
}

func (s *Service) Create(ctx context.Context, userID, householdID uuid.UUID) (*Session, error) {
	var session Session
	err := db.WithUserHouseholdTx(ctx, s.pool, userID, householdID, func(tx pgx.Tx) error {
		if _, _, err := households.RequireActiveMemberTx(ctx, tx, householdID, userID); err != nil {
			return err
		}
		expiresAt := time.Now().UTC().Add(30 * time.Minute)
		return tx.QueryRow(ctx, `
			INSERT INTO scan_jobs (
				household_id, requested_by, status, expires_at
			)
			VALUES ($1,$2,'QUEUED',$3)
			RETURNING id, household_id, requested_by, status, image_object_key,
			          processing_started_at, processing_completed_at, expires_at,
			          error_code, created_at, updated_at, confirmed_inventory_item_id
		`, householdID, userID, expiresAt).Scan(
			&session.ScanSessionID, &session.HouseholdID, &session.RequestedBy,
			&session.Status, &session.UploadURL, &session.ProcessingStartedAt,
			&session.ProcessingCompletedAt, &session.ExpiresAt, &session.ErrorCode,
			&session.CreatedAt, &session.UpdatedAt, &session.ConfirmedInventoryItemID,
		)
	})
	if err != nil {
		return nil, err
	}
	session.ImageUploaded = false
	return &session, nil
}

func (s *Service) Upload(ctx context.Context, userID, sessionID uuid.UUID, contentType string, file io.Reader) (*Session, error) {
	allowed := map[string]bool{
		"image/jpeg": true,
		"image/png":  true,
		"image/webp": true,
	}
	contentType = strings.ToLower(strings.TrimSpace(contentType))
	if !allowed[contentType] {
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "Unsupported image content type.",
			httpx.FieldError("image", "INVALID_CONTENT_TYPE", "must be JPEG, PNG, or WebP"))
	}

	var householdID uuid.UUID
	if err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			SELECT household_id FROM scan_jobs
			WHERE id = $1 AND requested_by = $2
		`, sessionID, userID).Scan(&householdID)
	}); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.NotFound("SCAN_SESSION_NOT_FOUND", "Scan session not found.")
		}
		return nil, httpx.InternalError(fmt.Errorf("load scan session: %w", err))
	}

	dir := filepath.Join(s.storageDir, "scans", householdID.String())
	if err := os.MkdirAll(dir, 0o750); err != nil {
		return nil, httpx.InternalError(fmt.Errorf("create scan storage directory: %w", err))
	}
	extension := map[string]string{
		"image/jpeg": ".jpg",
		"image/png":  ".png",
		"image/webp": ".webp",
	}[contentType]
	objectKey := filepath.Join("scans", householdID.String(), sessionID.String()+extension)
	fullPath := filepath.Join(s.storageDir, objectKey)
	dst, err := os.OpenFile(fullPath, os.O_WRONLY|os.O_CREATE|os.O_TRUNC, 0o600)
	if err != nil {
		return nil, httpx.InternalError(fmt.Errorf("open scan image: %w", err))
	}
	size, copyErr := io.Copy(dst, io.LimitReader(file, 10*1024*1024+1))
	closeErr := dst.Close()
	if closeErr != nil {
		return nil, httpx.InternalError(fmt.Errorf("close scan image: %w", closeErr))
	}
	if copyErr != nil {
		return nil, httpx.InternalError(fmt.Errorf("store scan image: %w", copyErr))
	}
	if size > 10*1024*1024 {
		_ = os.Remove(fullPath)
		return nil, httpx.UnprocessableEntity("VALIDATION_ERROR", "Scan image exceeds 10 MB.",
			httpx.FieldError("image", "FILE_TOO_LARGE", "must not exceed 10 MB"))
	}

	var session Session
	err = db.WithUserHouseholdTx(ctx, s.pool, userID, householdID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			UPDATE scan_jobs
			SET image_object_key = $3,
			    image_content_type = $4,
			    image_size_bytes = $5,
			    status = 'REVIEW_REQUIRED',
			    processing_completed_at = now()
			WHERE id = $1 AND household_id = $2
			  AND status IN ('QUEUED','UPLOADING')
			RETURNING id, household_id, requested_by, status, image_object_key,
			          processing_started_at, processing_completed_at, expires_at,
			          error_code, created_at, updated_at, confirmed_inventory_item_id
		`, sessionID, householdID, objectKey, contentType, size).Scan(
			&session.ScanSessionID, &session.HouseholdID, &session.RequestedBy,
			&session.Status, &session.UploadURL, &session.ProcessingStartedAt,
			&session.ProcessingCompletedAt, &session.ExpiresAt, &session.ErrorCode,
			&session.CreatedAt, &session.UpdatedAt, &session.ConfirmedInventoryItemID,
		)
	})
	if err != nil {
		return nil, err
	}
	session.ImageUploaded = true
	return &session, nil
}

func (s *Service) Cancel(ctx context.Context, userID, sessionID uuid.UUID) (*Session, error) {
	var session Session
	err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			UPDATE scan_jobs
			SET status = 'CANCELLED', error_code = NULL
			WHERE id = $1 AND requested_by = $2
			  AND status NOT IN ('CONFIRMED','CANCELLED','REJECTED')
			RETURNING id, household_id, requested_by, status, image_object_key,
			          processing_started_at, processing_completed_at, expires_at,
			          error_code, created_at, updated_at, confirmed_inventory_item_id
		`, sessionID, userID).Scan(
			&session.ScanSessionID, &session.HouseholdID, &session.RequestedBy,
			&session.Status, &session.UploadURL, &session.ProcessingStartedAt,
			&session.ProcessingCompletedAt, &session.ExpiresAt, &session.ErrorCode,
			&session.CreatedAt, &session.UpdatedAt, &session.ConfirmedInventoryItemID,
		)
	})
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.Conflict("SCAN_SESSION_FINALIZED", "Scan session cannot be cancelled.")
		}
		return nil, httpx.InternalError(fmt.Errorf("cancel scan session: %w", err))
	}
	session.ImageUploaded = session.UploadURL != nil
	return &session, nil
}

func (s *Service) Confirm(ctx context.Context, userID, sessionID uuid.UUID, req ConfirmRequest) (*ConfirmResult, error) {
	var householdID uuid.UUID
	var status string
	if err := db.WithUserTx(ctx, s.pool, userID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			SELECT household_id, status
			FROM scan_jobs
			WHERE id = $1 AND requested_by = $2
		`, sessionID, userID).Scan(&householdID, &status)
	}); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, httpx.NotFound("SCAN_SESSION_NOT_FOUND", "Scan session not found.")
		}
		return nil, httpx.InternalError(fmt.Errorf("load scan session: %w", err))
	}
	if status != "REVIEW_REQUIRED" {
		return nil, httpx.Conflict("SCAN_SESSION_NOT_REVIEWABLE", "Scan session is not awaiting review.")
	}

	itemRequest := inventory.CreateInventoryItemRequest{
		FoodProductID:     req.FoodProductID,
		Name:              req.Name,
		CategoryID:        req.CategoryID,
		Quantity:          req.Quantity,
		Unit:              req.Unit,
		StorageLocationID: req.StorageLocationID,
		StorageCondition:  req.StorageCondition,
		PurchaseDate:      req.PurchaseDate,
		PackageDate:       req.PackageDate,
		PackageDateType:   req.PackageDateType,
		OpenedAt:          req.OpenedAt,
		Notes:             req.Notes,
		IdempotencyKey:    req.IdempotencyKey,
	}
	idempotencyKey := ""
	if req.IdempotencyKey != nil {
		idempotencyKey = *req.IdempotencyKey
	}
	item, _, err := s.inventory.Create(ctx, userID, householdID, idempotencyKey, itemRequest)
	if err != nil {
		return nil, err
	}

	var session Session
	err = db.WithUserHouseholdTx(ctx, s.pool, userID, householdID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			UPDATE scan_jobs
			SET status = 'CONFIRMED',
			    confirmed_inventory_item_id = $3,
			    processing_completed_at = COALESCE(processing_completed_at, now())
			WHERE id = $1 AND household_id = $2
			  AND status = 'REVIEW_REQUIRED'
			RETURNING id, household_id, requested_by, status, image_object_key,
			          processing_started_at, processing_completed_at, expires_at,
			          error_code, created_at, updated_at, confirmed_inventory_item_id
		`, sessionID, householdID, item.ID).Scan(
			&session.ScanSessionID, &session.HouseholdID, &session.RequestedBy,
			&session.Status, &session.UploadURL, &session.ProcessingStartedAt,
			&session.ProcessingCompletedAt, &session.ExpiresAt, &session.ErrorCode,
			&session.CreatedAt, &session.UpdatedAt, &session.ConfirmedInventoryItemID,
		)
	})
	if err != nil {
		return nil, err
	}

	transactions, _, err := s.inventory.ListItemTransactions(
		ctx, userID, item.ID, inventory.TxInitialStock, "desc",
		httpx.PaginationParams{Page: 1, Limit: 1},
	)
	if err != nil {
		return nil, err
	}
	if len(transactions) == 0 {
		return nil, httpx.InternalError(fmt.Errorf("initial scan inventory transaction not found"))
	}
	session.ImageUploaded = session.UploadURL != nil
	return &ConfirmResult{
		ScanSession:        session,
		InventoryItem:      *item,
		InitialTransaction: transactions[0],
	}, nil
}
