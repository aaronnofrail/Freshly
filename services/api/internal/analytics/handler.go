package analytics

import (
	"net/http"
	"strings"

	"github.com/freshly/api/internal/httpx"
	"github.com/freshly/api/internal/middleware"
	"github.com/go-chi/chi/v5"
)

type Handler struct {
	svc *Service
}

func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

func (h *Handler) RegisterRoutes(r chi.Router) {
	r.Get("/households/{id}/analytics/overview", h.Overview)
}

func (h *Handler) Overview(w http.ResponseWriter, r *http.Request) {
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
	q := r.URL.Query()
	result, err := h.svc.HouseholdOverview(
		r.Context(),
		userID,
		householdID,
		strings.TrimSpace(q.Get("period")),
		strings.TrimSpace(q.Get("start_date")),
		strings.TrimSpace(q.Get("end_date")),
	)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, result)
}
