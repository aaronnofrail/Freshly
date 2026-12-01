package catalog

import (
	"net/http"
	"strings"

	"github.com/freshly/api/internal/httpx"
	"github.com/freshly/api/internal/middleware"
	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
)

// Handler exposes HTTP endpoints for global food catalog and household storage locations.
type Handler struct {
	svc *Service
}

// NewHandler creates a catalog HTTP Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

// RegisterRoutes mounts catalog and storage location routes under an authenticated router.
func (h *Handler) RegisterRoutes(r chi.Router) {
	r.Get("/food-categories", h.ListCategories)
	r.Get("/measurement-units", h.ListUnits)
	r.Get("/food-products", h.ListProducts)

	r.Get("/households/{id}/storage-locations", h.ListStorageLocations)
	r.Post("/households/{id}/storage-locations", h.CreateStorageLocation)
	r.Patch("/storage-locations/{id}", h.UpdateStorageLocation)
	r.Delete("/storage-locations/{id}", h.ArchiveStorageLocation)
}

func (h *Handler) ListCategories(w http.ResponseWriter, r *http.Request) {
	var parentID *uuid.UUID
	if raw := strings.TrimSpace(r.URL.Query().Get("parent_id")); raw != "" {
		parsed, err := uuid.Parse(raw)
		if err != nil {
			httpx.WriteError(w, r, httpx.BadRequest("INVALID_UUID", "parent_id must be a valid UUID.",
				httpx.FieldError("parent_id", "INVALID_UUID", "must be a valid UUID")))
			return
		}
		parentID = &parsed
	}

	items, err := h.svc.ListCategories(r.Context(), r.URL.Query().Get("search"), parentID)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, items)
}

func (h *Handler) ListUnits(w http.ResponseWriter, r *http.Request) {
	items, err := h.svc.ListUnits(r.Context(), r.URL.Query().Get("dimension"))
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, items)
}

func (h *Handler) ListProducts(w http.ResponseWriter, r *http.Request) {
	page, err := httpx.ParsePagination(r)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	var categoryID *uuid.UUID
	if raw := strings.TrimSpace(r.URL.Query().Get("category_id")); raw != "" {
		parsed, err := uuid.Parse(raw)
		if err != nil {
			httpx.WriteError(w, r, httpx.BadRequest("INVALID_UUID", "category_id must be a valid UUID.",
				httpx.FieldError("category_id", "INVALID_UUID", "must be a valid UUID")))
			return
		}
		categoryID = &parsed
	}

	items, total, err := h.svc.ListProducts(r.Context(), r.URL.Query().Get("search"), categoryID, page)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WritePaginated(w, r, http.StatusOK, items, page.Page, page.Limit, total)
}

func (h *Handler) ListStorageLocations(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	householdID, err := httpx.ParseUUIDParam(r, "id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	includeArchived := strings.EqualFold(strings.TrimSpace(r.URL.Query().Get("include_archived")), "true")
	items, err := h.svc.ListStorageLocations(r.Context(), userID, householdID, includeArchived)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, items)
}

func (h *Handler) CreateStorageLocation(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	householdID, err := httpx.ParseUUIDParam(r, "id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	var req CreateStorageLocationRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	loc, err := h.svc.CreateStorageLocation(r.Context(), userID, householdID, req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusCreated, loc)
}

func (h *Handler) UpdateStorageLocation(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	locationID, err := httpx.ParseUUIDParam(r, "id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	var req UpdateStorageLocationRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	loc, err := h.svc.UpdateStorageLocation(r.Context(), userID, locationID, req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, loc)
}

func (h *Handler) ArchiveStorageLocation(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	locationID, err := httpx.ParseUUIDParam(r, "id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	if err := h.svc.ArchiveStorageLocation(r.Context(), userID, locationID); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteNoContent(w)
}
