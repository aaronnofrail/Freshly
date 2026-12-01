package httpx

import (
	"bytes"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/mail"
	"net/url"
	"strconv"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
)

const maxJSONBodyBytes = 1 << 20 // 1 MiB

// PaginationParams represents validated page/limit parameters.
type PaginationParams struct {
	Page  int
	Limit int
}

// Offset returns the SQL OFFSET for the current page.
func (p PaginationParams) Offset() int {
	return (p.Page - 1) * p.Limit
}

// OptionalString distinguishes between an omitted JSON field, an explicit JSON null,
// and a non-null string value.
type OptionalString struct {
	Set   bool
	Value *string
}

func (o *OptionalString) UnmarshalJSON(data []byte) error {
	o.Set = true
	if bytes.Equal(bytes.TrimSpace(data), []byte("null")) {
		o.Value = nil
		return nil
	}
	var s string
	if err := json.Unmarshal(data, &s); err != nil {
		return err
	}
	o.Value = &s
	return nil
}

// DecodeJSON decodes a required JSON request body into dst with strict unknown-field rejection.
func DecodeJSON(w http.ResponseWriter, r *http.Request, dst any) error {
	return decodeJSON(w, r, dst, false)
}

// DecodeOptionalJSON decodes an optional JSON request body (empty body is permitted).
func DecodeOptionalJSON(w http.ResponseWriter, r *http.Request, dst any) error {
	return decodeJSON(w, r, dst, true)
}

func decodeJSON(w http.ResponseWriter, r *http.Request, dst any, allowEmpty bool) error {
	if r.Body == nil {
		if allowEmpty {
			return nil
		}
		return BadRequest("INVALID_REQUEST_BODY", "Request body is required.")
	}

	r.Body = http.MaxBytesReader(w, r.Body, maxJSONBodyBytes)
	dec := json.NewDecoder(r.Body)
	dec.DisallowUnknownFields()

	if err := dec.Decode(dst); err != nil {
		if errors.Is(err, io.EOF) {
			if allowEmpty {
				return nil
			}
			return BadRequest("INVALID_REQUEST_BODY", "Request body cannot be empty.")
		}
		var maxBytesErr *http.MaxBytesError
		if errors.As(err, &maxBytesErr) {
			return BadRequest("REQUEST_TOO_LARGE", "Request body exceeds maximum allowed size.")
		}
		return BadRequest("INVALID_JSON", "Malformed JSON request body.")
	}

	// Reject trailing garbage after the first JSON value.
	var extra any
	if err := dec.Decode(&extra); err != io.EOF {
		return BadRequest("INVALID_JSON", "Request body must contain a single JSON object.")
	}
	return nil
}

// ParseUUIDParam parses a required UUID path parameter from Chi.
func ParseUUIDParam(r *http.Request, name string) (uuid.UUID, error) {
	raw := strings.TrimSpace(chi.URLParam(r, name))
	id, err := uuid.Parse(raw)
	if err != nil {
		return uuid.Nil, BadRequest("INVALID_UUID", "Invalid identifier format.", FieldError(name, "INVALID_UUID", "must be a valid UUID"))
	}
	return id, nil
}

// ParsePagination parses and validates `page` (default 1) and `limit` (default 20, max 100).
func ParsePagination(r *http.Request) (PaginationParams, error) {
	params := PaginationParams{Page: 1, Limit: 20}
	q := r.URL.Query()

	if rawPage := strings.TrimSpace(q.Get("page")); rawPage != "" {
		page, err := strconv.Atoi(rawPage)
		if err != nil || page < 1 {
			return params, BadRequest("INVALID_PAGINATION", "Invalid pagination parameters.", FieldError("page", "INVALID_PAGE", "page must be an integer >= 1"))
		}
		params.Page = page
	}

	if rawLimit := strings.TrimSpace(q.Get("limit")); rawLimit != "" {
		limit, err := strconv.Atoi(rawLimit)
		if err != nil || limit < 1 || limit > 100 {
			return params, BadRequest("INVALID_PAGINATION", "Invalid pagination parameters.", FieldError("limit", "INVALID_LIMIT", "limit must be an integer between 1 and 100"))
		}
		params.Limit = limit
	}

	return params, nil
}

// NormalizeEmail trims whitespace and converts email to canonical lowercase.
func NormalizeEmail(email string) string {
	return strings.ToLower(strings.TrimSpace(email))
}

// ValidateEmail checks whether a normalized email is syntactically valid.
func ValidateEmail(email string) bool {
	if email == "" || len(email) > 254 {
		return false
	}
	if strings.ContainsAny(email, " <>\t\r\n") {
		return false
	}
	addr, err := mail.ParseAddress(email)
	if err != nil || addr.Address != email {
		return false
	}
	parts := strings.Split(email, "@")
	if len(parts) != 2 || parts[0] == "" || !strings.Contains(parts[1], ".") {
		return false
	}
	if strings.HasPrefix(parts[1], ".") || strings.HasSuffix(parts[1], ".") {
		return false
	}
	return true
}

// ValidateHTTPURL checks whether raw is a valid http or https URL.
func ValidateHTTPURL(raw string) bool {
	if len(raw) == 0 || len(raw) > 2048 {
		return false
	}
	u, err := url.ParseRequestURI(raw)
	if err != nil {
		return false
	}
	scheme := strings.ToLower(u.Scheme)
	return (scheme == "http" || scheme == "https") && u.Host != ""
}

// ValidateTimezone checks whether tz is a valid IANA timezone name.
func ValidateTimezone(tz string) bool {
	if strings.TrimSpace(tz) == "" {
		return false
	}
	_, err := time.LoadLocation(tz)
	return err == nil
}
