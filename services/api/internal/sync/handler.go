package sync

import (
	"net/http"
	"strings"

	"github.com/freshly/api/internal/httpx"
	"github.com/freshly/api/internal/middleware"
	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
)

type Handler struct {
	svc *Service
}

func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

func (h *Handler) RegisterRoutes(r chi.Router) {
	r.Post("/sync/devices", h.RegisterDevice)
	r.Post("/sync/operations", h.Submit)
	r.Get("/sync/changes", h.Changes)
}

type registerDeviceRequest struct {
	DeviceIdentifier string `json:"device_identifier"`
	Platform         string `json:"platform"`
}

func (h *Handler) RegisterDevice(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	var req registerDeviceRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	device, err := h.svc.RegisterDevice(r.Context(), userID, req.DeviceIdentifier, req.Platform)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusCreated, device)
}

type submitRequest struct {
	DeviceID   uuid.UUID        `json:"device_id"`
	Operations []OperationInput `json:"operations"`
}

func (h *Handler) Submit(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	var req submitRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	if req.DeviceID == uuid.Nil {
		httpx.WriteError(w, r, httpx.UnprocessableEntity("VALIDATION_ERROR", "device_id is required.",
			httpx.FieldError("device_id", "REQUIRED", "must be a valid UUID")))
		return
	}
	if len(req.Operations) == 0 || len(req.Operations) > 100 {
		httpx.WriteError(w, r, httpx.UnprocessableEntity("VALIDATION_ERROR", "operations must contain 1 to 100 items.",
			httpx.FieldError("operations", "INVALID_COUNT", "must contain 1 to 100 items")))
		return
	}
	result, err := h.svc.Submit(r.Context(), userID, req.DeviceID, req.Operations)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, result)
}

func (h *Handler) Changes(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	rawHouseholdID := strings.TrimSpace(r.URL.Query().Get("household_id"))
	if rawHouseholdID == "" {
		httpx.WriteError(w, r, httpx.BadRequest("HOUSEHOLD_REQUIRED", "household_id is required.",
			httpx.FieldError("household_id", "REQUIRED", "must be a valid UUID")))
		return
	}
	householdID, err := uuid.Parse(rawHouseholdID)
	if err != nil {
		httpx.WriteError(w, r, httpx.BadRequest("INVALID_UUID", "household_id must be a valid UUID.",
			httpx.FieldError("household_id", "INVALID_UUID", "must be a valid UUID")))
		return
	}
	page, err := httpx.ParsePagination(r)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	result, err := h.svc.Changes(r.Context(), userID, householdID, r.URL.Query().Get("cursor"), page.Limit)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, result)
}
