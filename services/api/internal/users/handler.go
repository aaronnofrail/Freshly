package users

import (
	"net/http"

	"github.com/freshly/api/internal/httpx"
	"github.com/freshly/api/internal/middleware"
	"github.com/go-chi/chi/v5"
)

// Handler exposes HTTP endpoints for the authenticated user's profile and account lifecycle.
type Handler struct {
	svc *Service
}

// NewHandler creates a users HTTP Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

// RegisterRoutes mounts /users/me routes under an authenticated router.
func (h *Handler) RegisterRoutes(r chi.Router) {
	r.Get("/users/me", h.GetMe)
	r.Patch("/users/me", h.UpdateMe)
	r.Delete("/users/me", h.DeleteMe)
}

func (h *Handler) GetMe(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	user, err := h.svc.GetMe(r.Context(), userID)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, user)
}

func (h *Handler) UpdateMe(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	var req UpdateProfileRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	user, err := h.svc.UpdateMe(r.Context(), userID, req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, user)
}

func (h *Handler) DeleteMe(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	var req DeleteAccountRequest
	if err := httpx.DecodeOptionalJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	if err := h.svc.DeleteMe(r.Context(), userID, req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteNoContent(w)
}
