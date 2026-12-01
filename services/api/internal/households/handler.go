package households

import (
	"net/http"

	"github.com/freshly/api/internal/httpx"
	"github.com/freshly/api/internal/middleware"
	"github.com/go-chi/chi/v5"
)

// Handler exposes HTTP endpoints for households, memberships, and invitations.
type Handler struct {
	svc *Service
}

// NewHandler creates a households HTTP Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

// RegisterRoutes mounts household and invitation routes under an authenticated router.
func (h *Handler) RegisterRoutes(r chi.Router) {
	r.Post("/households", h.Create)
	r.Get("/households", h.List)
	r.Get("/households/{id}", h.Get)
	r.Patch("/households/{id}", h.Update)
	r.Post("/households/{id}/invitations", h.CreateInvitation)
	r.Get("/households/{id}/invitations", h.ListInvitations)
	r.Delete("/households/{id}/invitations/{invitationId}", h.RevokeInvitation)
	r.Get("/households/{id}/members", h.ListMembers)
	r.Patch("/households/{id}/members/{userId}", h.UpdateMemberRole)
	r.Delete("/households/{id}/members/{userId}", h.RemoveMember)
	r.Post("/households/{id}/transfer-ownership", h.TransferOwnership)
	r.Post("/households/{id}/archive", h.Archive)

	r.Post("/invitations/{token}/accept", h.AcceptInvitation)
	r.Post("/invitations/{token}/reject", h.RejectInvitation)
}

func (h *Handler) Create(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	var req CreateHouseholdRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	hh, err := h.svc.Create(r.Context(), userID, req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusCreated, hh)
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
	items, total, err := h.svc.List(r.Context(), userID, r.URL.Query().Get("status"), page)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WritePaginated(w, r, http.StatusOK, items, page.Page, page.Limit, total)
}

func (h *Handler) Get(w http.ResponseWriter, r *http.Request) {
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
	hh, err := h.svc.Get(r.Context(), userID, householdID)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, hh)
}

func (h *Handler) Update(w http.ResponseWriter, r *http.Request) {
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
	var req UpdateHouseholdRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	hh, err := h.svc.Update(r.Context(), userID, householdID, req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, hh)
}

func (h *Handler) CreateInvitation(w http.ResponseWriter, r *http.Request) {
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
	var req CreateInvitationRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	inv, err := h.svc.CreateInvitation(r.Context(), userID, householdID, req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusCreated, inv)
}

func (h *Handler) ListInvitations(w http.ResponseWriter, r *http.Request) {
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
	page, err := httpx.ParsePagination(r)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	items, total, err := h.svc.ListInvitations(r.Context(), userID, householdID, r.URL.Query().Get("status"), page)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WritePaginated(w, r, http.StatusOK, items, page.Page, page.Limit, total)
}

func (h *Handler) RevokeInvitation(w http.ResponseWriter, r *http.Request) {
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
	invitationID, err := httpx.ParseUUIDParam(r, "invitationId")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	if err := h.svc.RevokeInvitation(r.Context(), userID, householdID, invitationID); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteNoContent(w)
}

func (h *Handler) AcceptInvitation(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	token := chi.URLParam(r, "token")
	member, err := h.svc.AcceptInvitation(r.Context(), userID, token)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, member)
}

func (h *Handler) RejectInvitation(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, r, httpx.Unauthorized("UNAUTHORIZED", "Authentication required."))
		return
	}
	token := chi.URLParam(r, "token")
	inv, err := h.svc.RejectInvitation(r.Context(), userID, token)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, inv)
}

func (h *Handler) ListMembers(w http.ResponseWriter, r *http.Request) {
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
	page, err := httpx.ParsePagination(r)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	items, total, err := h.svc.ListMembers(r.Context(), userID, householdID, r.URL.Query().Get("status"), page)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WritePaginated(w, r, http.StatusOK, items, page.Page, page.Limit, total)
}

func (h *Handler) UpdateMemberRole(w http.ResponseWriter, r *http.Request) {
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
	targetUserID, err := httpx.ParseUUIDParam(r, "userId")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	var req UpdateMemberRoleRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	member, err := h.svc.UpdateMemberRole(r.Context(), userID, householdID, targetUserID, req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, member)
}

func (h *Handler) RemoveMember(w http.ResponseWriter, r *http.Request) {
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
	targetUserID, err := httpx.ParseUUIDParam(r, "userId")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	if err := h.svc.RemoveMember(r.Context(), userID, householdID, targetUserID); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteNoContent(w)
}

func (h *Handler) TransferOwnership(w http.ResponseWriter, r *http.Request) {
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
	var req TransferOwnershipRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	hh, err := h.svc.TransferOwnership(r.Context(), userID, householdID, req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, hh)
}

func (h *Handler) Archive(w http.ResponseWriter, r *http.Request) {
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
	hh, err := h.svc.Archive(r.Context(), userID, householdID)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, hh)
}
