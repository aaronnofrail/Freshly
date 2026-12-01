package households

import (
	"context"
	"time"

	"github.com/google/uuid"
)

const (
	RoleOwner  = "OWNER"
	RoleMember = "MEMBER"

	HouseholdStatusActive   = "ACTIVE"
	HouseholdStatusArchived = "ARCHIVED"

	MembershipStatusActive  = "ACTIVE"
	MembershipStatusRemoved = "REMOVED"
	MembershipStatusLeft    = "LEFT"

	InvitationStatusPending  = "PENDING"
	InvitationStatusAccepted = "ACCEPTED"
	InvitationStatusRejected = "REJECTED"
	InvitationStatusRevoked  = "REVOKED"
	InvitationStatusExpired  = "EXPIRED"
)

// Household matches OpenAPI Household schema.
type Household struct {
	ID          uuid.UUID  `json:"id"`
	Name        string     `json:"name"`
	Timezone    string     `json:"timezone"`
	CreatedBy   uuid.UUID  `json:"created_by"`
	Status      string     `json:"status"`
	MyRole      *string    `json:"my_role"`
	MemberCount int        `json:"member_count"`
	CreatedAt   time.Time  `json:"created_at"`
	UpdatedAt   time.Time  `json:"updated_at"`
	DeletedAt   *time.Time `json:"deleted_at"`
}

// HouseholdMember matches OpenAPI HouseholdMember schema.
type HouseholdMember struct {
	ID               uuid.UUID `json:"id"`
	HouseholdID      uuid.UUID `json:"household_id"`
	UserID           uuid.UUID `json:"user_id"`
	DisplayName      string    `json:"display_name"`
	Email            string    `json:"email"`
	AvatarURL        *string   `json:"avatar_url"`
	Role             string    `json:"role"`
	MembershipStatus string    `json:"membership_status"`
	JoinedAt         time.Time `json:"joined_at"`
	CreatedAt        time.Time `json:"created_at"`
	UpdatedAt        time.Time `json:"updated_at"`
}

// HouseholdInvitation matches OpenAPI HouseholdInvitation schema.
type HouseholdInvitation struct {
	ID            uuid.UUID  `json:"id"`
	HouseholdID   uuid.UUID  `json:"household_id"`
	HouseholdName *string    `json:"household_name"`
	InvitedEmail  string     `json:"invited_email"`
	InvitedBy     uuid.UUID  `json:"invited_by"`
	Role          string     `json:"role"`
	Status        string     `json:"status"`
	ExpiresAt     time.Time  `json:"expires_at"`
	AcceptedAt    *time.Time `json:"accepted_at"`
	CreatedAt     time.Time  `json:"created_at"`
}

type CreateHouseholdRequest struct {
	Name     string `json:"name"`
	Timezone string `json:"timezone"`
}

type UpdateHouseholdRequest struct {
	Name     *string `json:"name"`
	Timezone *string `json:"timezone"`
}

type CreateInvitationRequest struct {
	InvitedEmail string `json:"invited_email"`
	Role         string `json:"role"`
}

type UpdateMemberRoleRequest struct {
	Role string `json:"role"`
}

type TransferOwnershipRequest struct {
	NewOwnerUserID uuid.UUID `json:"new_owner_user_id"`
}

// InvitationNotifier delivers household invitation tokens out-of-band without logging secrets.
type InvitationNotifier interface {
	SendHouseholdInvitation(ctx context.Context, householdID uuid.UUID, householdName, invitedEmail, rawToken string, expiresAt time.Time) error
}

// NoopInvitationNotifier is the default out-of-band invitation notifier.
type NoopInvitationNotifier struct{}

func (NoopInvitationNotifier) SendHouseholdInvitation(context.Context, uuid.UUID, string, string, string, time.Time) error {
	return nil
}
