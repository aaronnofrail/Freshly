package notifications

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
	r.Get("/notifications", h.List)
	r.Patch("/notifications/{id}/read", h.MarkRead)
	r.Post("/notifications/read-all", h.MarkAllRead)
	r.Get("/notification-preferences", h.GetPreferences)
	r.Patch("/notification-preferences", h.UpdatePreferences)
}

func (h *Handler) List(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	page, err := httpx.ParsePagination(r)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	var householdID *uuid.UUID
	if raw := strings.TrimSpace(r.URL.Query().Get("household_id")); raw != "" {
		parsed, err := uuid.Parse(raw)
		if err != nil {
			httpx.WriteError(w, r, httpx.BadRequest("INVALID_UUID", "household_id must be a valid UUID.",
				httpx.FieldError("household_id", "INVALID_UUID", "must be a valid UUID")))
			return
		}
		householdID = &parsed
	}
	unreadOnly := strings.EqualFold(strings.TrimSpace(r.URL.Query().Get("unread_only")), "true")
	items, total, err := h.svc.List(r.Context(), userID, unreadOnly, householdID, r.URL.Query().Get("notification_type"), page)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WritePaginated(w, r, http.StatusOK, items, page.Page, page.Limit, total)
}

func (h *Handler) MarkRead(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	id, err := httpx.ParseUUIDParam(r, "id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	item, err := h.svc.MarkRead(r.Context(), userID, id)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, item)
}

func (h *Handler) MarkAllRead(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	var req struct {
		HouseholdID *uuid.UUID `json:"household_id"`
	}
	if r.Body != nil {
		_ = httpx.DecodeJSON(w, r, &req)
	}
	result, err := h.svc.MarkAllRead(r.Context(), userID, req.HouseholdID)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, result)
}

func (h *Handler) GetPreferences(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	result, err := h.svc.GetPreferences(r.Context(), userID)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, result)
}

func (h *Handler) UpdatePreferences(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	var req UpdatePreferencesRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	result, err := h.svc.UpdatePreferences(r.Context(), userID, req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, result)
}
