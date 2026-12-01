package inventory

import (
	"net/http"
	"strings"
	"time"

	"github.com/freshly/api/internal/httpx"
	"github.com/freshly/api/internal/middleware"
	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
)

// Handler exposes HTTP endpoints for household inventory items and the append-only transaction ledger.
type Handler struct {
	svc *Service
}

// NewHandler creates an inventory HTTP Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

// RegisterRoutes mounts inventory and transaction routes under an authenticated router.
func (h *Handler) RegisterRoutes(r chi.Router) {
	r.Post("/households/{id}/inventory", h.Create)
	r.Get("/households/{id}/inventory", h.List)
	r.Get("/households/{id}/consumption-history", h.ListConsumptionHistory)
	r.Get("/households/{id}/waste-history", h.ListWasteHistory)

	r.Get("/inventory/{id}", h.Get)
	r.Patch("/inventory/{id}", h.Update)
	r.Delete("/inventory/{id}", h.Archive)
	r.Post("/inventory/{id}/restore", h.Restore)

	r.Post("/inventory/{id}/consumption-records", h.RecordConsumption)
	r.Post("/inventory/{id}/waste-records", h.RecordWaste)
	r.Post("/inventory/{id}/adjustments", h.AdjustStock)
	r.Get("/inventory/{id}/transactions", h.ListTransactions)
}

func (h *Handler) Create(w http.ResponseWriter, r *http.Request) {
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
	var req CreateInventoryItemRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	item, replayed, err := h.svc.Create(r.Context(), userID, householdID, r.Header.Get("Idempotency-Key"), req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	status := http.StatusCreated
	if replayed {
		status = http.StatusOK
	}
	httpx.WriteJSON(w, r, status, item)
}

func (h *Handler) List(w http.ResponseWriter, r *http.Request) {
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

	q := r.URL.Query()
	catID, err := parseOptionalUUIDQuery(q.Get("category_id"), "category_id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	locID, err := parseOptionalUUIDQuery(q.Get("storage_location_id"), "storage_location_id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}

	items, total, err := h.svc.List(r.Context(), userID, householdID, ListInventoryFilter{
		Search:            q.Get("search"),
		CategoryID:        catID,
		StorageLocationID: locID,
		Priority:          q.Get("priority"),
		Status:            q.Get("status"),
		Sort:              q.Get("sort"),
		Order:             q.Get("order"),
	}, page)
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
	itemID, err := httpx.ParseUUIDParam(r, "id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	item, err := h.svc.Get(r.Context(), userID, itemID)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, item)
}

func (h *Handler) Update(w http.ResponseWriter, r *http.Request) {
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
	var req UpdateInventoryItemRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	item, err := h.svc.Update(r.Context(), userID, itemID, req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, item)
}

func (h *Handler) Archive(w http.ResponseWriter, r *http.Request) {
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
	if err := h.svc.Archive(r.Context(), userID, itemID); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteNoContent(w)
}

func (h *Handler) Restore(w http.ResponseWriter, r *http.Request) {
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
	item, err := h.svc.Restore(r.Context(), userID, itemID)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, item)
}

func (h *Handler) RecordConsumption(w http.ResponseWriter, r *http.Request) {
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
	var req CreateConsumptionRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	res, replayed, err := h.svc.RecordConsumption(r.Context(), userID, itemID, r.Header.Get("Idempotency-Key"), req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	status := http.StatusCreated
	if replayed {
		status = http.StatusOK
	}
	httpx.WriteJSON(w, r, status, res)
}

func (h *Handler) RecordWaste(w http.ResponseWriter, r *http.Request) {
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
	var req CreateWasteRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	res, replayed, err := h.svc.RecordWaste(r.Context(), userID, itemID, r.Header.Get("Idempotency-Key"), req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	status := http.StatusCreated
	if replayed {
		status = http.StatusOK
	}
	httpx.WriteJSON(w, r, status, res)
}

func (h *Handler) AdjustStock(w http.ResponseWriter, r *http.Request) {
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
	var req CreateAdjustmentRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	res, replayed, err := h.svc.AdjustStock(r.Context(), userID, itemID, r.Header.Get("Idempotency-Key"), req)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	status := http.StatusCreated
	if replayed {
		status = http.StatusOK
	}
	httpx.WriteJSON(w, r, status, res)
}

func (h *Handler) ListTransactions(w http.ResponseWriter, r *http.Request) {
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
	q := r.URL.Query()
	items, total, err := h.svc.ListItemTransactions(r.Context(), userID, itemID, q.Get("transaction_type"), q.Get("order"), page)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WritePaginated(w, r, http.StatusOK, items, page.Page, page.Limit, total)
}

func (h *Handler) ListConsumptionHistory(w http.ResponseWriter, r *http.Request) {
	h.listHouseholdHistory(w, r, TxConsumed)
}

func (h *Handler) ListWasteHistory(w http.ResponseWriter, r *http.Request) {
	h.listHouseholdHistory(w, r, TxWasted)
}

func (h *Handler) listHouseholdHistory(w http.ResponseWriter, r *http.Request, txType string) {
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

	q := r.URL.Query()
	startDate, err := parseOptionalDateQuery(q.Get("start_date"), "start_date")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	endDate, err := parseOptionalDateQuery(q.Get("end_date"), "end_date")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	itemID, err := parseOptionalUUIDQuery(q.Get("inventory_item_id"), "inventory_item_id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	actorID, err := parseOptionalUUIDQuery(q.Get("actor_user_id"), "actor_user_id")
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}

	items, total, err := h.svc.ListHistory(r.Context(), userID, householdID, txType, ListHistoryFilter{
		StartDate:       startDate,
		EndDate:         endDate,
		Reason:          q.Get("reason"),
		InventoryItemID: itemID,
		ActorUserID:     actorID,
		Sort:            q.Get("sort"),
		Order:           q.Get("order"),
	}, page)
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WritePaginated(w, r, http.StatusOK, items, page.Page, page.Limit, total)
}

func parseOptionalUUIDQuery(raw, field string) (*uuid.UUID, error) {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return nil, nil
	}
	parsed, err := uuid.Parse(trimmed)
	if err != nil || parsed == uuid.Nil {
		return nil, httpx.BadRequest("INVALID_UUID", "Invalid UUID query parameter.",
			httpx.FieldError(field, "INVALID_UUID", "must be a valid UUID"))
	}
	return &parsed, nil
}

func parseOptionalDateQuery(raw, field string) (*time.Time, error) {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return nil, nil
	}
	parsed, err := time.Parse("2006-01-02", trimmed)
	if err != nil {
		return nil, httpx.BadRequest("INVALID_DATE", "Invalid date query parameter.",
			httpx.FieldError(field, "INVALID_DATE", "must be YYYY-MM-DD"))
	}
	d := time.Date(parsed.Year(), parsed.Month(), parsed.Day(), 0, 0, 0, 0, time.UTC)
	return &d, nil
}
