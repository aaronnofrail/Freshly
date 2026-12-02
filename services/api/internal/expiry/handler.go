package expiry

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
	r.Post("/inventory/{id}/expiry-evaluations", h.Trigger)
	r.Get("/inventory/{id}/expiry-evaluations", h.List)
	r.Get("/inventory/{id}/expiry-evaluations/latest", h.Latest)
	r.Get("/households/{id}/expiry-priorities", h.Priorities)
	r.Get("/households/{id}/planner/recommendations", h.Planner)
}

func (h *Handler) Trigger(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	itemID, err := httpx.ParseUUIDParam(r, "id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}

	var req TriggerEvaluationRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	result, err := h.svc.TriggerItemByID(r.Context(), userID, itemID, req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusCreated, result)
}

func (h *Handler) List(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	itemID, err := httpx.ParseUUIDParam(r, "id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	page, err := httpx.ParsePagination(r)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	items, total, err := h.svc.ListEvaluationsByID(r.Context(), userID, itemID, page)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WritePaginated(w, r, http.StatusOK, items, page.Page, page.Limit, total)
}

func (h *Handler) Latest(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	itemID, err := httpx.ParseUUIDParam(r, "id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	result, err := h.svc.GetLatestEvaluationByID(r.Context(), userID, itemID)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, result)
}

func (h *Handler) Priorities(w http.ResponseWriter, r *http.Request) {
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
	status := strings.TrimSpace(r.URL.Query().Get("status"))
	priority := strings.TrimSpace(r.URL.Query().Get("priority"))
	result, err := h.svc.HouseholdPriorities(r.Context(), userID, householdID, status, priority)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, result)
}

func (h *Handler) Planner(w http.ResponseWriter, r *http.Request) {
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
	limit := 20
	page, err := httpx.ParsePagination(r)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	limit = page.Limit

	categoryID, err := parseOptionalUUID(r, "category_id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	locationID, err := parseOptionalUUID(r, "storage_location_id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	result, err := h.svc.PlannerRecommendations(r.Context(), userID, householdID, categoryID, locationID, limit)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, result)
}

func parseOptionalUUID(r *http.Request, name string) (*uuid.UUID, error) {
	raw := strings.TrimSpace(r.URL.Query().Get(name))
	if raw == "" {
		return nil, nil
	}
	parsed, err := uuid.Parse(raw)
	if err != nil {
		return nil, httpx.BadRequest("INVALID_UUID", name+" must be a valid UUID.",
			httpx.FieldError(name, "INVALID_UUID", "must be a valid UUID"))
	}
	return &parsed, nil
}
