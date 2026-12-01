import React from 'react';
import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { Household } from '@/lib/api/types';
import { HouseholdManagementPanel } from './HouseholdManagementPanel';

const pushToastMock = vi.fn();
const switchHouseholdMock = vi.fn();
const refetchHouseholdsMock = vi.fn().mockResolvedValue(undefined);
const createInvitationMutate = vi.fn().mockResolvedValue({});
const revokeInvitationMutate = vi.fn().mockResolvedValue({});
const removeMemberMutate = vi.fn().mockResolvedValue({});
const transferOwnershipMutate = vi.fn().mockResolvedValue({});
const archiveHouseholdMutate = vi.fn().mockResolvedValue({});
const createLocationMutate = vi.fn().mockResolvedValue({});
const updateLocationMutate = vi.fn().mockResolvedValue({});

const invitationsHookSpy = vi.fn();

vi.mock('@/lib/providers/AppProviders', () => ({
  useAuth: () => ({
    user: {
      id: 'user-owner',
      email: 'owner@example.com',
      display_name: 'Owner User',
      email_verified: true,
      status: 'ACTIVE',
      created_at: '2026-01-01T00:00:00Z',
      updated_at: '2026-01-01T00:00:00Z',
    },
  }),
  useHousehold: () => ({
    activeHouseholdId: 'hh-1',
    switchHousehold: switchHouseholdMock,
    refetchHouseholds: refetchHouseholdsMock,
  }),
  useToast: () => ({ pushToast: pushToastMock }),
}));

vi.mock('@/lib/api/hooks', () => ({
  useHouseholdMembers: () => ({
    isLoading: false,
    error: null,
    refetch: vi.fn(),
    data: {
      data: [
        {
          id: 'mem-1',
          household_id: 'hh-1',
          user_id: 'user-owner',
          display_name: 'Owner User',
          email: 'owner@example.com',
          role: 'OWNER',
          membership_status: 'ACTIVE',
          joined_at: '2026-01-01T00:00:00Z',
          created_at: '2026-01-01T00:00:00Z',
          updated_at: '2026-01-01T00:00:00Z',
        },
        {
          id: 'mem-2',
          household_id: 'hh-1',
          user_id: 'user-member',
          display_name: 'Sam Member',
          email: 'sam@example.com',
          role: 'MEMBER',
          membership_status: 'ACTIVE',
          joined_at: '2026-02-01T00:00:00Z',
          created_at: '2026-02-01T00:00:00Z',
          updated_at: '2026-02-01T00:00:00Z',
        },
      ],
    },
  }),
  useHouseholdInvitations: (householdId: string, enabled: boolean) => {
    invitationsHookSpy(householdId, enabled);
    return {
      isLoading: false,
      error: null,
      refetch: vi.fn(),
      data: {
        data: enabled
          ? [
              {
                id: 'inv-1',
                household_id: householdId,
                invited_email: 'pending@example.com',
                invited_by: 'user-owner',
                role: 'MEMBER',
                status: 'PENDING',
                expires_at: '2026-06-01T00:00:00Z',
                created_at: '2026-05-01T00:00:00Z',
              },
            ]
          : [],
      },
    };
  },
  useStorageLocations: () => ({
    isLoading: false,
    error: null,
    refetch: vi.fn(),
    data: {
      data: [
        {
          id: 'loc-1',
          household_id: 'hh-1',
          name: 'Main Fridge',
          storage_type: 'REFRIGERATOR',
          created_at: '2026-01-01T00:00:00Z',
          updated_at: '2026-01-01T00:00:00Z',
        },
      ],
    },
  }),
  useUpdateHousehold: () => ({ isPending: false, mutateAsync: vi.fn() }),
  useArchiveHousehold: () => ({ isPending: false, mutateAsync: archiveHouseholdMutate }),
  useCreateInvitation: () => ({ isPending: false, mutateAsync: createInvitationMutate }),
  useRevokeInvitation: () => ({ isPending: false, mutateAsync: revokeInvitationMutate }),
  useUpdateMemberRole: () => ({ isPending: false, mutateAsync: vi.fn() }),
  useRemoveMember: () => ({ isPending: false, mutateAsync: removeMemberMutate }),
  useTransferOwnership: () => ({ isPending: false, mutateAsync: transferOwnershipMutate }),
  useCreateStorageLocation: () => ({ isPending: false, mutateAsync: createLocationMutate }),
  useUpdateStorageLocation: () => ({ isPending: false, mutateAsync: updateLocationMutate }),
  useArchiveStorageLocation: () => ({ isPending: false, mutateAsync: vi.fn() }),
}));

function makeHousehold(role: 'OWNER' | 'MEMBER'): Household {
  return {
    id: 'hh-1',
    name: 'Home Kitchen',
    timezone: 'Asia/Jakarta',
    created_by: 'user-owner',
    status: 'ACTIVE',
    my_role: role,
    member_count: 2,
    created_at: '2026-01-01T00:00:00Z',
    updated_at: '2026-01-01T00:00:00Z',
  };
}

describe('HouseholdManagementPanel role gating and actions', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('hides Owner-only controls and disables invitation queries when user is MEMBER', () => {
    render(<HouseholdManagementPanel household={makeHousehold('MEMBER')} />);

    expect(invitationsHookSpy).toHaveBeenCalledWith('hh-1', false);
    expect(screen.getByText(/You are a/i)).toBeInTheDocument();
    expect(screen.queryByText(/Invitations \(Owner Only\)/i)).not.toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /archive$/i })).not.toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /transfer ownership/i })).not.toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /remove/i })).not.toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /edit details/i })).not.toBeInTheDocument();

    // Storage locations remain accessible to household members
    expect(screen.getByText('Main Fridge')).toBeInTheDocument();
  });

  it('allows OWNER to invite, revoke, remove member, transfer ownership, archive, and add storage location', async () => {
    const user = userEvent.setup();
    const onArchived = vi.fn();

    render(<HouseholdManagementPanel household={makeHousehold('OWNER')} onArchived={onArchived} />);

    expect(invitationsHookSpy).toHaveBeenCalledWith('hh-1', true);
    expect(screen.getByText('pending@example.com')).toBeInTheDocument();

    // Invite a member
    await user.type(screen.getByLabelText(/Invitee Email/i), 'new@example.com');
    await user.click(screen.getByRole('button', { name: /send invite/i }));
    await waitFor(() => {
      expect(createInvitationMutate).toHaveBeenCalledWith({
        invited_email: 'new@example.com',
        role: 'MEMBER',
      });
    });

    // Revoke pending invitation
    await user.click(screen.getByRole('button', { name: /^revoke$/i }));
    await waitFor(() => {
      expect(revokeInvitationMutate).toHaveBeenCalledWith('inv-1');
    });

    // Transfer ownership confirmation modal
    await user.click(screen.getByRole('button', { name: /transfer ownership/i }));
    await user.click(screen.getByRole('button', { name: /confirm transfer/i }));
    await waitFor(() => {
      expect(transferOwnershipMutate).toHaveBeenCalledWith('user-member');
    });

    // Remove member confirmation modal
    await user.click(screen.getByRole('button', { name: /^remove$/i }));
    await user.click(screen.getByRole('button', { name: /remove member/i }));
    await waitFor(() => {
      expect(removeMemberMutate).toHaveBeenCalledWith('user-member');
    });

    // Add storage location
    await user.type(screen.getByLabelText(/Location Name/i), 'Garage Freezer');
    await user.selectOptions(screen.getByLabelText(/Storage Type/i), 'FREEZER');
    await user.click(screen.getByRole('button', { name: /add location/i }));
    await waitFor(() => {
      expect(createLocationMutate).toHaveBeenCalledWith({
        name: 'Garage Freezer',
        storage_type: 'FREEZER',
      });
    });

    // Archive household
    await user.click(screen.getByRole('button', { name: /^archive$/i }));
    await user.click(screen.getByRole('button', { name: /confirm archive/i }));
    await waitFor(() => {
      expect(archiveHouseholdMutate).toHaveBeenCalledWith('hh-1');
    });
    expect(onArchived).toHaveBeenCalledWith('hh-1');
  });
});
