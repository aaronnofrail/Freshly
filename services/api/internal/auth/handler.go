package auth

import (
	"net/http"
	"strings"
	"time"

	"github.com/freshly/api/internal/config"
	"github.com/freshly/api/internal/httpx"
	"github.com/freshly/api/internal/middleware"
	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
)

const RefreshCookieName = "freshly_refresh_token"

// Handler exposes HTTP endpoints for authentication and session management.
type Handler struct {
	svc *Service
	cfg *config.Config
}

// NewHandler creates an auth HTTP Handler.
func NewHandler(svc *Service, cfg *config.Config) *Handler {
	return &Handler{svc: svc, cfg: cfg}
}

// RegisterPublicRoutes mounts unauthenticated (or optional-auth) auth routes.
func (h *Handler) RegisterPublicRoutes(r chi.Router, tm *TokenManager) {
	r.Post("/auth/register", h.Register)
	r.Post("/auth/login", h.Login)
	r.Post("/auth/google", h.LoginWithGoogle)
	r.Post("/auth/refresh", h.Refresh)
	r.Post("/auth/verify-email", h.VerifyEmail)
	r.Post("/auth/forgot-password", h.ForgotPassword)
	r.Post("/auth/reset-password", h.ResetPassword)

	r.With(OptionalAuthenticate(tm)).Post("/auth/logout", h.Logout)
}

// RegisterProtectedRoutes mounts authenticated auth routes.
func (h *Handler) RegisterProtectedRoutes(r chi.Router) {
	r.Get("/auth/me", h.Me)
}

func (h *Handler) Register(w http.ResponseWriter, r *http.Request) {
	var req RegisterRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	resp, err := h.svc.Register(r.Context(), req, extractSessionMeta(r))
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	h.setRefreshCookie(w, resp.RefreshToken)
	httpx.WriteJSON(w, r, http.StatusCreated, resp)
}

func (h *Handler) Login(w http.ResponseWriter, r *http.Request) {
	var req LoginRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	resp, err := h.svc.Login(r.Context(), req, extractSessionMeta(r))
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	h.setRefreshCookie(w, resp.RefreshToken)
	httpx.WriteJSON(w, r, http.StatusOK, resp)
}

func (h *Handler) LoginWithGoogle(w http.ResponseWriter, r *http.Request) {
	var req GoogleAuthRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	resp, err := h.svc.LoginWithGoogle(r.Context(), req, extractSessionMeta(r))
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	h.setRefreshCookie(w, resp.RefreshToken)
	httpx.WriteJSON(w, r, http.StatusOK, resp)
}

func (h *Handler) Refresh(w http.ResponseWriter, r *http.Request) {
	var req RefreshTokenRequest
	if err := httpx.DecodeOptionalJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	rawToken := strings.TrimSpace(req.RefreshToken)
	if rawToken == "" {
		if cookie, err := r.Cookie(RefreshCookieName); err == nil {
			rawToken = strings.TrimSpace(cookie.Value)
		}
	}
	resp, err := h.svc.Refresh(r.Context(), rawToken, extractSessionMeta(r))
	if err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	h.setRefreshCookie(w, resp.RefreshToken)
	httpx.WriteJSON(w, r, http.StatusOK, resp)
}

func (h *Handler) Logout(w http.ResponseWriter, r *http.Request) {
	var req LogoutRequest
	if err := httpx.DecodeOptionalJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	rawToken := strings.TrimSpace(req.RefreshToken)
	if rawToken == "" {
		if cookie, err := r.Cookie(RefreshCookieName); err == nil {
			rawToken = strings.TrimSpace(cookie.Value)
		}
	}
	userID, _ := middleware.UserIDFromContext(r.Context())
	if err := h.svc.Logout(r.Context(), userID, rawToken, req.RevokeAll); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	h.clearRefreshCookie(w)
	httpx.WriteNoContent(w)
}

func (h *Handler) Me(w http.ResponseWriter, r *http.Request) {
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

func (h *Handler) VerifyEmail(w http.ResponseWriter, r *http.Request) {
	var req VerifyEmailRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	if err := h.svc.VerifyEmail(r.Context(), req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, httpx.ActionMessage{Message: "Email verified successfully."})
}

func (h *Handler) ForgotPassword(w http.ResponseWriter, r *http.Request) {
	var req ForgotPasswordRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	if err := h.svc.ForgotPassword(r.Context(), req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, httpx.ActionMessage{
		Message: "If an account exists for that email, password reset instructions have been sent.",
	})
}

func (h *Handler) ResetPassword(w http.ResponseWriter, r *http.Request) {
	var req ResetPasswordRequest
	if err := httpx.DecodeJSON(w, r, &req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	if err := h.svc.ResetPassword(r.Context(), req); err != nil {
		httpx.WriteError(w, r, err)
		return
	}
	httpx.WriteJSON(w, r, http.StatusOK, httpx.ActionMessage{Message: "Password has been reset successfully."})
}

func (h *Handler) setRefreshCookie(w http.ResponseWriter, token string) {
	if token == "" {
		return
	}
	maxAge := int(h.cfg.RefreshTokenTTL.Seconds())
	if maxAge <= 0 {
		maxAge = 30 * 24 * 3600
	}
	http.SetCookie(w, &http.Cookie{
		Name:     RefreshCookieName,
		Value:    token,
		Path:     "/",
		Domain:   h.cfg.CookieDomain,
		MaxAge:   maxAge,
		Expires:  time.Now().UTC().Add(time.Duration(maxAge) * time.Second),
		HttpOnly: true,
		Secure:   h.cfg.CookieSecure,
		SameSite: http.SameSiteLaxMode,
	})
}

func (h *Handler) clearRefreshCookie(w http.ResponseWriter) {
	http.SetCookie(w, &http.Cookie{
		Name:     RefreshCookieName,
		Value:    "",
		Path:     "/",
		Domain:   h.cfg.CookieDomain,
		MaxAge:   -1,
		Expires:  time.Unix(0, 0).UTC(),
		HttpOnly: true,
		Secure:   h.cfg.CookieSecure,
		SameSite: http.SameSiteLaxMode,
	})
}

func extractSessionMeta(r *http.Request) SessionMetadata {
	var meta SessionMetadata
	if ip := strings.TrimSpace(middleware.ClientIP(r)); ip != "" {
		meta.IPAddress = &ip
	}
	if ua := strings.TrimSpace(r.UserAgent()); ua != "" {
		if len(ua) > 512 {
			ua = ua[:512]
		}
		meta.UserAgent = &ua
	}
	if dn := strings.TrimSpace(r.Header.Get("X-Device-Name")); dn != "" {
		if len(dn) > 120 {
			dn = dn[:120]
		}
		meta.DeviceName = &dn
	}
	_ = uuid.Nil // keep uuid import unused-free if needed later
	return meta
}
