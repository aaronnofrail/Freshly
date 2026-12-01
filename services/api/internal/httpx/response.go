package httpx

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"time"
)

type ctxKey string

const requestIDCtxKey ctxKey = "request_id"

// WithRequestID stores the request ID in the context.
func WithRequestID(ctx context.Context, id string) context.Context {
	return context.WithValue(ctx, requestIDCtxKey, id)
}

// RequestIDFromContext retrieves the request ID from the context, if present.
func RequestIDFromContext(ctx context.Context) string {
	if v, ok := ctx.Value(requestIDCtxKey).(string); ok {
		return v
	}
	return ""
}

// ResponseMeta matches the OpenAPI ResponseMeta schema.
type ResponseMeta struct {
	RequestID  string          `json:"request_id,omitempty"`
	Timestamp  time.Time       `json:"timestamp"`
	Pagination *PaginationMeta `json:"pagination,omitempty"`
}

// PaginationMeta matches the OpenAPI PaginationMeta schema.
type PaginationMeta struct {
	Page       int  `json:"page"`
	Limit      int  `json:"limit"`
	TotalItems int  `json:"total_items"`
	TotalPages int  `json:"total_pages"`
	HasNext    bool `json:"has_next"`
	HasPrev    bool `json:"has_prev"`
}

// Envelope wraps successful JSON responses per the API contract.
type Envelope[T any] struct {
	Data T             `json:"data"`
	Meta *ResponseMeta `json:"meta,omitempty"`
}

// ErrorDetail matches the OpenAPI ErrorDetail schema.
type ErrorDetail struct {
	Field   *string `json:"field"`
	Code    string  `json:"code"`
	Message string  `json:"message"`
}

// ErrorObject matches the OpenAPI ErrorObject schema.
type ErrorObject struct {
	Code    string        `json:"code"`
	Message string        `json:"message"`
	Details []ErrorDetail `json:"details"`
}

// ErrorResponse matches the OpenAPI ErrorResponse schema.
type ErrorResponse struct {
	Error ErrorObject `json:"error"`
}

// ActionMessage matches the OpenAPI ActionMessage schema.
type ActionMessage struct {
	Message string `json:"message"`
}

// AppError represents a domain/HTTP error safe to serialize to API clients.
type AppError struct {
	Status  int
	Code    string
	Message string
	Details []ErrorDetail
	Err     error // Internal cause; never serialized to clients.
}

func (e *AppError) Error() string {
	if e.Err != nil {
		return e.Code + ": " + e.Message + " (" + e.Err.Error() + ")"
	}
	return e.Code + ": " + e.Message
}

func (e *AppError) Unwrap() error {
	return e.Err
}

// WithCause attaches an internal error cause to AppError.
func (e *AppError) WithCause(err error) *AppError {
	e.Err = err
	return e
}

// WithDetails attaches field-level error details to AppError.
func (e *AppError) WithDetails(details ...ErrorDetail) *AppError {
	e.Details = append(e.Details, details...)
	return e
}

// FieldError constructs an ErrorDetail targeting a specific input field.
func FieldError(field, code, message string) ErrorDetail {
	f := field
	return ErrorDetail{
		Field:   &f,
		Code:    code,
		Message: message,
	}
}

func BadRequest(code, message string, details ...ErrorDetail) *AppError {
	return &AppError{Status: http.StatusBadRequest, Code: code, Message: message, Details: details}
}

func Unauthorized(code, message string) *AppError {
	return &AppError{Status: http.StatusUnauthorized, Code: code, Message: message}
}

func Forbidden(code, message string) *AppError {
	return &AppError{Status: http.StatusForbidden, Code: code, Message: message}
}

func NotFound(code, message string) *AppError {
	return &AppError{Status: http.StatusNotFound, Code: code, Message: message}
}

func Conflict(code, message string) *AppError {
	return &AppError{Status: http.StatusConflict, Code: code, Message: message}
}

func UnprocessableEntity(code, message string, details ...ErrorDetail) *AppError {
	return &AppError{Status: http.StatusUnprocessableEntity, Code: code, Message: message, Details: details}
}

func TooManyRequests(code, message string) *AppError {
	return &AppError{Status: http.StatusTooManyRequests, Code: code, Message: message}
}

func InternalError(err error) *AppError {
	return &AppError{
		Status:  http.StatusInternalServerError,
		Code:    "INTERNAL_ERROR",
		Message: "An unexpected internal error occurred.",
		Err:     err,
	}
}

func ServiceUnavailable(code, message string) *AppError {
	return &AppError{Status: http.StatusServiceUnavailable, Code: code, Message: message}
}

// WriteJSON writes a standard success envelope with metadata.
func WriteJSON[T any](w http.ResponseWriter, r *http.Request, status int, data T) {
	payload := Envelope[T]{
		Data: data,
		Meta: &ResponseMeta{
			RequestID: RequestIDFromContext(r.Context()),
			Timestamp: time.Now().UTC(),
		},
	}
	writeRawJSON(w, status, payload)
}

// WritePaginated writes a standard paginated list envelope.
func WritePaginated[T any](w http.ResponseWriter, r *http.Request, status int, data T, page, limit, totalItems int) {
	totalPages := 0
	if limit > 0 && totalItems > 0 {
		totalPages = (totalItems + limit - 1) / limit
	}
	payload := Envelope[T]{
		Data: data,
		Meta: &ResponseMeta{
			RequestID: RequestIDFromContext(r.Context()),
			Timestamp: time.Now().UTC(),
			Pagination: &PaginationMeta{
				Page:       page,
				Limit:      limit,
				TotalItems: totalItems,
				TotalPages: totalPages,
				HasNext:    page < totalPages,
				HasPrev:    page > 1 && totalPages > 0,
			},
		},
	}
	writeRawJSON(w, status, payload)
}

// WriteNoContent writes HTTP 204 No Content.
func WriteNoContent(w http.ResponseWriter) {
	w.WriteHeader(http.StatusNoContent)
}

// WriteError maps err to a standard ErrorResponse JSON envelope.
func WriteError(w http.ResponseWriter, r *http.Request, err error) {
	var appErr *AppError
	if !errors.As(err, &appErr) {
		appErr = InternalError(err)
	}

	if appErr.Status >= http.StatusInternalServerError {
		slog.ErrorContext(r.Context(), "internal server error",
			"request_id", RequestIDFromContext(r.Context()),
			"code", appErr.Code,
			"error", appErr.Err,
		)
	}

	details := appErr.Details
	if details == nil {
		details = []ErrorDetail{}
	}

	writeRawJSON(w, appErr.Status, ErrorResponse{
		Error: ErrorObject{
			Code:    appErr.Code,
			Message: appErr.Message,
			Details: details,
		},
	})
}

func writeRawJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}
