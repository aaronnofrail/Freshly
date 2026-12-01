package users

import (
	"github.com/freshly/api/internal/httpx"
)

// UpdateProfileRequest matches OpenAPI UpdateUserProfileRequest.
type UpdateProfileRequest struct {
	DisplayName *string              `json:"display_name"`
	AvatarURL   httpx.OptionalString `json:"avatar_url"`
}

// DeleteAccountRequest matches OpenAPI DeleteAccountRequest.
type DeleteAccountRequest struct {
	Password string `json:"password"`
	Reason   string `json:"reason"`
}
