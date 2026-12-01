'use client';

import React, { useEffect, useState } from 'react';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import {
  Archive,
  ArrowRightLeft,
  Check,
  Edit3,
  Mail,
  MapPin,
  Plus,
  Shield,
  Trash2,
  UserMinus,
  UserPlus,
  Users,
} from 'lucide-react';
import type {
  Household,
  HouseholdMember,
  HouseholdRole,
  StorageLocation,
  StorageLocationType,
} from '@/lib/api/types';
import {
  useArchiveHousehold,
  useArchiveStorageLocation,
  useCreateInvitation,
  useCreateStorageLocation,
  useHouseholdInvitations,
  useHouseholdMembers,
  useRemoveMember,
  useRevokeInvitation,
  useStorageLocations,
  useTransferOwnership,
  useUpdateHousehold,
  useUpdateMemberRole,
  useUpdateStorageLocation,
} from '@/lib/api/hooks';
import { ApiError, getErrorMessage } from '@/lib/api/errors';
import { useAuth, useHousehold, useToast } from '@/lib/providers/AppProviders';
import {
  STORAGE_LOCATION_TYPES,
  createHouseholdSchema,
  inviteMemberSchema,
  storageLocationSchema,
} from '@/lib/validation/schemas';
import {
  STORAGE_LOCATION_TYPE_LABELS,
  formatDateOnly,
  formatDateTime,
} from '@/lib/utils/format';
import { Button } from '@/components/ui/Button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';
import { FormField, Input, Select } from '@/components/ui/Field';
import { Modal } from '@/components/ui/Modal';
import { EmptyState, ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';

interface EditHouseholdValues {
  name: string;
  timezone: string;
}

interface InviteValues {
  invited_email: string;
  role: HouseholdRole;
}

interface StorageLocationValues {
  name: string;
  storage_type: StorageLocationType;
}

export interface HouseholdManagementPanelProps {
  household: Household;
  onArchived?: (archivedHouseholdId: string) => void;
}

export function HouseholdManagementPanel({
  household,
  onArchived,
}: HouseholdManagementPanelProps) {
  const { user } = useAuth();
  const { activeHouseholdId, switchHousehold, refetchHouseholds } = useHousehold();
  const { pushToast } = useToast();

  const isOwner = household.my_role === 'OWNER';
  const isArchived = household.status === 'ARCHIVED';
  const isActiveContext = household.id === activeHouseholdId;

  // Queries
  const membersQuery = useHouseholdMembers(household.id);
  const invitationsQuery = useHouseholdInvitations(household.id, isOwner);
  const [includeArchivedLocations, setIncludeArchivedLocations] = useState(false);
  const locationsQuery = useStorageLocations(household.id, includeArchivedLocations);

  // Mutations
  const updateHousehold = useUpdateHousehold(household.id);
  const archiveHousehold = useArchiveHousehold();
  const createInvitation = useCreateInvitation(household.id);
  const revokeInvitation = useRevokeInvitation(household.id);
  const updateMemberRole = useUpdateMemberRole(household.id);
  const removeMember = useRemoveMember(household.id);
  const transferOwnership = useTransferOwnership(household.id);
  const createLocation = useCreateStorageLocation(household.id);
  const updateLocation = useUpdateStorageLocation(household.id);
  const archiveLocation = useArchiveStorageLocation(household.id);

  // Modal / Edit States
  const [editingDetails, setEditingDetails] = useState(false);
  const [archiveModalOpen, setArchiveModalOpen] = useState(false);
  const [memberToRemove, setMemberToRemove] = useState<HouseholdMember | null>(null);
  const [transferTarget, setTransferTarget] = useState<HouseholdMember | null>(null);
  const [editingLocation, setEditingLocation] = useState<StorageLocation | null>(null);
  const [locationToArchive, setLocationToArchive] = useState<StorageLocation | null>(null);

  // Forms
  const householdForm = useForm<EditHouseholdValues>({
    resolver: zodResolver(createHouseholdSchema),
    defaultValues: {
      name: household.name,
      timezone: household.timezone,
    },
  });

  useEffect(() => {
    householdForm.reset({
      name: household.name,
      timezone: household.timezone,
    });
    setEditingDetails(false);
  }, [household.id, household.name, household.timezone, householdForm]);

  const inviteForm = useForm<InviteValues>({
    resolver: zodResolver(inviteMemberSchema),
    defaultValues: {
      invited_email: '',
      role: 'MEMBER',
    },
  });

  const addLocationForm = useForm<StorageLocationValues>({
    resolver: zodResolver(storageLocationSchema),
    defaultValues: {
      name: '',
      storage_type: 'REFRIGERATOR',
    },
  });

  const editLocationForm = useForm<StorageLocationValues>({
    resolver: zodResolver(storageLocationSchema),
    defaultValues: {
      name: '',
      storage_type: 'REFRIGERATOR',
    },
  });

  useEffect(() => {
    if (editingLocation) {
      editLocationForm.reset({
        name: editingLocation.name,
        storage_type: editingLocation.storage_type,
      });
    }
  }, [editingLocation, editLocationForm]);

  const members = membersQuery.data?.data ?? [];
  const invitations = invitationsQuery.data?.data ?? [];
  const locations = locationsQuery.data?.data ?? [];

  const handleSaveHousehold = async (values: EditHouseholdValues) => {
    try {
      await updateHousehold.mutateAsync({
        name: values.name.trim(),
        timezone: values.timezone.trim(),
      });
      setEditingDetails(false);
      pushToast({
        title: 'Household updated',
        description: `Saved changes to "${values.name.trim()}".`,
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Unable to update household',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleArchiveHousehold = async () => {
    try {
      await archiveHousehold.mutateAsync(household.id);
      setArchiveModalOpen(false);
      await refetchHouseholds();
      pushToast({
        title: 'Household archived',
        description: `"${household.name}" was archived while preserving historical records.`,
        variant: 'info',
      });
      onArchived?.(household.id);
    } catch (err) {
      pushToast({
        title: 'Unable to archive household',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleInviteSubmit = async (values: InviteValues) => {
    try {
      await createInvitation.mutateAsync({
        invited_email: values.invited_email.trim(),
        role: values.role,
      });
      inviteForm.reset({ invited_email: '', role: 'MEMBER' });
      pushToast({
        title: 'Invitation sent',
        description: `Invited ${values.invited_email.trim()} as ${values.role}.`,
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Unable to send invitation',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleRevokeInvitation = async (invitationId: string, email: string) => {
    try {
      await revokeInvitation.mutateAsync(invitationId);
      pushToast({
        title: 'Invitation revoked',
        description: `Revoked pending invitation for ${email}.`,
        variant: 'info',
      });
    } catch (err) {
      pushToast({
        title: 'Unable to revoke invitation',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleRoleChange = async (member: HouseholdMember, nextRole: HouseholdRole) => {
    if (member.role === nextRole) return;
    try {
      await updateMemberRole.mutateAsync({
        userId: member.user_id,
        payload: { role: nextRole },
      });
      pushToast({
        title: 'Member role updated',
        description: `${member.display_name ?? member.email ?? 'Member'} is now ${nextRole}.`,
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Unable to change role',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleConfirmRemoveMember = async () => {
    if (!memberToRemove) return;
    try {
      await removeMember.mutateAsync(memberToRemove.user_id);
      pushToast({
        title: 'Member removed',
        description: `Removed ${memberToRemove.display_name ?? memberToRemove.email ?? 'member'} from ${household.name}.`,
        variant: 'info',
      });
      setMemberToRemove(null);
    } catch (err) {
      pushToast({
        title: 'Unable to remove member',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleConfirmTransferOwnership = async () => {
    if (!transferTarget) return;
    try {
      await transferOwnership.mutateAsync(transferTarget.user_id);
      pushToast({
        title: 'Ownership transferred',
        description: `${transferTarget.display_name ?? transferTarget.email ?? 'Member'} is now the household Owner.`,
        variant: 'success',
      });
      setTransferTarget(null);
    } catch (err) {
      pushToast({
        title: 'Ownership transfer failed',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleAddLocation = async (values: StorageLocationValues) => {
    try {
      await createLocation.mutateAsync({
        name: values.name.trim(),
        storage_type: values.storage_type,
      });
      addLocationForm.reset({ name: '', storage_type: 'REFRIGERATOR' });
      pushToast({
        title: 'Storage location added',
        description: `Created "${values.name.trim()}".`,
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Unable to add storage location',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleSaveLocationEdit = async (values: StorageLocationValues) => {
    if (!editingLocation) return;
    try {
      await updateLocation.mutateAsync({
        locationId: editingLocation.id,
        payload: {
          name: values.name.trim(),
          storage_type: values.storage_type,
        },
      });
      setEditingLocation(null);
      pushToast({
        title: 'Storage location updated',
        description: `Saved "${values.name.trim()}".`,
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Unable to update storage location',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleConfirmArchiveLocation = async () => {
    if (!locationToArchive) return;
    try {
      await archiveLocation.mutateAsync(locationToArchive.id);
      pushToast({
        title: 'Storage location archived',
        description: `Archived "${locationToArchive.name}".`,
        variant: 'info',
      });
      setLocationToArchive(null);
    } catch (err) {
      pushToast({
        title: 'Unable to archive storage location',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  return (
    <div className="space-y-6">
      {/* Household Overview & Owner Settings */}
      <Card>
        <CardHeader className="flex flex-wrap items-start justify-between gap-3">
          <div>
            <div className="flex flex-wrap items-center gap-2">
              <CardTitle>{household.name}</CardTitle>
              <span className="rounded-control-sm border border-border bg-background px-2 py-0.5 font-mono text-[11px] font-semibold uppercase text-text-secondary">
                {household.my_role ?? 'MEMBER'}
              </span>
              {isActiveContext ? (
                <span className="inline-flex items-center gap-1 rounded-control-sm border border-success/40 bg-[#EEF7F2] px-2 py-0.5 text-[11px] font-semibold text-[#1D593A]">
                  <Check className="h-3 w-3" aria-hidden="true" />
                  <span>Active Household</span>
                </span>
              ) : null}
              {isArchived ? (
                <span className="rounded-control-sm border border-warning/40 bg-[#FEF7EC] px-2 py-0.5 text-[11px] font-semibold text-[#8F550C]">
                  ARCHIVED
                </span>
              ) : null}
            </div>
            <CardDescription>
              Timezone: <span className="font-mono">{household.timezone}</span> · Created{' '}
              {formatDateOnly(household.created_at)}
            </CardDescription>
          </div>

          <div className="flex flex-wrap gap-2">
            {!isActiveContext && !isArchived ? (
              <Button
                variant="secondary"
                size="sm"
                onClick={() => {
                  switchHousehold(household.id);
                  pushToast({
                    title: 'Active household switched',
                    description: `Now viewing ${household.name}.`,
                    variant: 'info',
                  });
                }}
              >
                Set as Active
              </Button>
            ) : null}
            {isOwner && !isArchived ? (
              <>
                <Button
                  variant="secondary"
                  size="sm"
                  onClick={() => setEditingDetails((prev) => !prev)}
                >
                  <Edit3 className="h-3.5 w-3.5" aria-hidden="true" />
                  <span>{editingDetails ? 'Cancel Edit' : 'Edit Details'}</span>
                </Button>
                <Button
                  variant="destructive"
                  size="sm"
                  onClick={() => setArchiveModalOpen(true)}
                >
                  <Archive className="h-3.5 w-3.5" aria-hidden="true" />
                  <span>Archive</span>
                </Button>
              </>
            ) : null}
          </div>
        </CardHeader>

        <CardContent className="space-y-4">
          {!isOwner ? (
            <div className="flex items-start gap-2.5 rounded-control border border-info/30 bg-[#EFF5F9] px-4 py-3 text-xs text-[#2B4960]">
              <Shield className="mt-0.5 h-4 w-4 shrink-0 text-info" aria-hidden="true" />
              <p>
                You are a <strong>Member</strong> of this household. Only household Owners can
                edit household settings, invite or remove members, transfer ownership, or archive
                the household.
              </p>
            </div>
          ) : null}

          {editingDetails && isOwner ? (
            <form
              onSubmit={householdForm.handleSubmit(handleSaveHousehold)}
              className="grid grid-cols-1 gap-4 rounded-control border border-border bg-background p-4 sm:grid-cols-2"
              noValidate
            >
              <FormField
                id="edit-household-name"
                label="Household Name"
                required
                error={householdForm.formState.errors.name?.message}
              >
                <Input
                  id="edit-household-name"
                  hasError={Boolean(householdForm.formState.errors.name)}
                  {...householdForm.register('name')}
                />
              </FormField>

              <FormField
                id="edit-household-timezone"
                label="Timezone"
                required
                error={householdForm.formState.errors.timezone?.message}
              >
                <Input
                  id="edit-household-timezone"
                  hasError={Boolean(householdForm.formState.errors.timezone)}
                  {...householdForm.register('timezone')}
                />
              </FormField>

              <div className="flex justify-end gap-2 sm:col-span-2">
                <Button
                  type="button"
                  variant="secondary"
                  size="sm"
                  onClick={() => setEditingDetails(false)}
                >
                  Cancel
                </Button>
                <Button
                  type="submit"
                  size="sm"
                  isLoading={updateHousehold.isPending}
                  loadingLabel="Saving..."
                >
                  Save Changes
                </Button>
              </div>
            </form>
          ) : null}
        </CardContent>
      </Card>

      {/* Members */}
      <Card>
        <CardHeader>
          <div className="flex items-center gap-2">
            <Users className="h-4 w-4 text-primary" aria-hidden="true" />
            <CardTitle>Household Members</CardTitle>
          </div>
          <CardDescription>
            Active members share isolated inventory, expiry priorities, and analytics for{' '}
            {household.name}.
          </CardDescription>
        </CardHeader>
        <CardContent>
          {membersQuery.isLoading ? (
            <LoadingSkeleton rows={3} label="Loading household members" />
          ) : membersQuery.error ? (
            <ErrorState
              title="Unable to load members"
              message={getErrorMessage(membersQuery.error)}
              isForbidden={
                membersQuery.error instanceof ApiError && membersQuery.error.status === 403
              }
              onRetry={() => void membersQuery.refetch()}
            />
          ) : members.length === 0 ? (
            <EmptyState
              title="No active members found"
              description="Active members for this household will appear here."
            />
          ) : (
            <ul className="divide-y divide-border">
              {members.map((member) => {
                const isSelf = member.user_id === user?.id;
                return (
                  <li
                    key={member.id}
                    className="flex flex-wrap items-center justify-between gap-3 py-3 first:pt-0 last:pb-0"
                  >
                    <div className="min-w-0 flex-1">
                      <div className="flex flex-wrap items-center gap-2">
                        <p className="text-sm font-semibold text-text-primary">
                          {member.display_name || member.email || 'Household Member'}
                        </p>
                        {isSelf ? (
                          <span className="rounded bg-background px-1.5 py-0.5 text-[11px] font-medium text-text-secondary">
                            You
                          </span>
                        ) : null}
                        <span
                          className={`rounded-control-sm border px-2 py-0.5 font-mono text-[11px] font-semibold uppercase ${
                            member.role === 'OWNER'
                              ? 'border-primary/30 bg-[#EAF1EC] text-primary'
                              : 'border-border bg-background text-text-secondary'
                          }`}
                        >
                          {member.role}
                        </span>
                      </div>
                      <p className="mt-0.5 text-xs text-text-secondary">
                        {member.email ? `${member.email} · ` : ''}Joined{' '}
                        {formatDateOnly(member.joined_at)}
                      </p>
                    </div>

                    {isOwner && !isSelf && !isArchived ? (
                      <div className="flex flex-wrap items-center gap-2">
                        <Select
                          aria-label={`Role for ${member.display_name || member.email || 'member'}`}
                          value={member.role}
                          onChange={(e) =>
                            void handleRoleChange(member, e.target.value as HouseholdRole)
                          }
                          disabled={updateMemberRole.isPending}
                          className="!w-auto py-1 text-xs"
                        >
                          <option value="MEMBER">MEMBER</option>
                          <option value="OWNER">OWNER</option>
                        </Select>

                        <Button
                          variant="secondary"
                          size="sm"
                          onClick={() => setTransferTarget(member)}
                        >
                          <ArrowRightLeft className="h-3.5 w-3.5" aria-hidden="true" />
                          <span>Transfer Ownership</span>
                        </Button>

                        <Button
                          variant="destructive"
                          size="sm"
                          onClick={() => setMemberToRemove(member)}
                        >
                          <UserMinus className="h-3.5 w-3.5" aria-hidden="true" />
                          <span>Remove</span>
                        </Button>
                      </div>
                    ) : null}
                  </li>
                );
              })}
            </ul>
          )}
        </CardContent>
      </Card>

      {/* Invitations (Owner-Only) */}
      {isOwner ? (
        <Card>
          <CardHeader>
            <div className="flex items-center gap-2">
              <Mail className="h-4 w-4 text-primary" aria-hidden="true" />
              <CardTitle>Invitations (Owner Only)</CardTitle>
            </div>
            <CardDescription>
              Invite people by email and manage pending invitations for {household.name}.
            </CardDescription>
          </CardHeader>
          <CardContent className="space-y-5">
            {!isArchived ? (
              <form
                onSubmit={inviteForm.handleSubmit(handleInviteSubmit)}
                className="grid grid-cols-1 gap-3 rounded-control border border-border bg-background p-4 sm:grid-cols-12"
                noValidate
              >
                <div className="sm:col-span-6">
                  <FormField
                    id="invite-email"
                    label="Invitee Email"
                    required
                    error={inviteForm.formState.errors.invited_email?.message}
                  >
                    <Input
                      id="invite-email"
                      type="email"
                      placeholder="member@example.com"
                      hasError={Boolean(inviteForm.formState.errors.invited_email)}
                      {...inviteForm.register('invited_email')}
                    />
                  </FormField>
                </div>
                <div className="sm:col-span-3">
                  <FormField
                    id="invite-role"
                    label="Role"
                    required
                    error={inviteForm.formState.errors.role?.message}
                  >
                    <Select
                      id="invite-role"
                      hasError={Boolean(inviteForm.formState.errors.role)}
                      {...inviteForm.register('role')}
                    >
                      <option value="MEMBER">Member</option>
                      <option value="OWNER">Owner</option>
                    </Select>
                  </FormField>
                </div>
                <div className="flex items-end sm:col-span-3">
                  <Button
                    type="submit"
                    className="w-full"
                    isLoading={createInvitation.isPending}
                    loadingLabel="Sending..."
                  >
                    <UserPlus className="h-4 w-4" aria-hidden="true" />
                    <span>Send Invite</span>
                  </Button>
                </div>
              </form>
            ) : null}

            {invitationsQuery.isLoading ? (
              <LoadingSkeleton rows={2} label="Loading household invitations" />
            ) : invitationsQuery.error ? (
              <ErrorState
                title="Unable to load invitations"
                message={getErrorMessage(invitationsQuery.error)}
                onRetry={() => void invitationsQuery.refetch()}
              />
            ) : invitations.length === 0 ? (
              <EmptyState
                title="No invitations yet"
                description="Invitations you send will appear here so you can track or revoke them."
              />
            ) : (
              <ul className="divide-y divide-border">
                {invitations.map((inv) => {
                  const isPending = inv.status === 'PENDING';
                  return (
                    <li
                      key={inv.id}
                      className="flex flex-wrap items-center justify-between gap-3 py-3 first:pt-0 last:pb-0"
                    >
                      <div className="min-w-0 flex-1">
                        <div className="flex flex-wrap items-center gap-2">
                          <p className="text-sm font-medium text-text-primary">
                            {inv.invited_email}
                          </p>
                          <span className="rounded bg-background px-1.5 py-0.5 font-mono text-[11px] font-semibold text-text-secondary">
                            {inv.role}
                          </span>
                          <span
                            className={`rounded-control-sm border px-2 py-0.5 font-mono text-[11px] font-semibold ${
                              isPending
                                ? 'border-warning/40 bg-[#FEF7EC] text-[#8F550C]'
                                : inv.status === 'ACCEPTED'
                                  ? 'border-success/40 bg-[#EEF7F2] text-[#1D593A]'
                                  : 'border-border bg-background text-text-secondary'
                            }`}
                          >
                            {inv.status}
                          </span>
                        </div>
                        <p className="mt-0.5 text-xs text-text-secondary">
                          Sent {formatDateTime(inv.created_at)} · Expires{' '}
                          {formatDateTime(inv.expires_at)}
                        </p>
                      </div>

                      {isPending ? (
                        <Button
                          variant="secondary"
                          size="sm"
                          isLoading={revokeInvitation.isPending}
                          onClick={() => void handleRevokeInvitation(inv.id, inv.invited_email)}
                        >
                          Revoke
                        </Button>
                      ) : null}
                    </li>
                  );
                })}
              </ul>
            )}
          </CardContent>
        </Card>
      ) : null}

      {/* Storage Locations */}
      <Card>
        <CardHeader className="flex flex-wrap items-start justify-between gap-3">
          <div>
            <div className="flex items-center gap-2">
              <MapPin className="h-4 w-4 text-primary" aria-hidden="true" />
              <CardTitle>Storage Locations</CardTitle>
            </div>
            <CardDescription>
              Organize refrigerators, freezers, and pantries used when recording inventory items.
            </CardDescription>
          </div>
          <label className="inline-flex cursor-pointer items-center gap-2 text-xs font-medium text-text-secondary">
            <input
              type="checkbox"
              checked={includeArchivedLocations}
              onChange={(e) => setIncludeArchivedLocations(e.target.checked)}
              className="h-4 w-4 rounded border-border text-primary"
            />
            <span>Show archived</span>
          </label>
        </CardHeader>

        <CardContent className="space-y-5">
          {!isArchived ? (
            <form
              onSubmit={addLocationForm.handleSubmit(handleAddLocation)}
              className="grid grid-cols-1 gap-3 rounded-control border border-border bg-background p-4 sm:grid-cols-12"
              noValidate
            >
              <div className="sm:col-span-6">
                <FormField
                  id="new-location-name"
                  label="Location Name"
                  required
                  error={addLocationForm.formState.errors.name?.message}
                >
                  <Input
                    id="new-location-name"
                    placeholder="e.g., Main Fridge, Garage Freezer"
                    hasError={Boolean(addLocationForm.formState.errors.name)}
                    {...addLocationForm.register('name')}
                  />
                </FormField>
              </div>
              <div className="sm:col-span-3">
                <FormField
                  id="new-location-type"
                  label="Storage Type"
                  required
                  error={addLocationForm.formState.errors.storage_type?.message}
                >
                  <Select
                    id="new-location-type"
                    hasError={Boolean(addLocationForm.formState.errors.storage_type)}
                    {...addLocationForm.register('storage_type')}
                  >
                    {STORAGE_LOCATION_TYPES.map((t) => (
                      <option key={t} value={t}>
                        {STORAGE_LOCATION_TYPE_LABELS[t]}
                      </option>
                    ))}
                  </Select>
                </FormField>
              </div>
              <div className="flex items-end sm:col-span-3">
                <Button
                  type="submit"
                  className="w-full"
                  isLoading={createLocation.isPending}
                  loadingLabel="Adding..."
                >
                  <Plus className="h-4 w-4" aria-hidden="true" />
                  <span>Add Location</span>
                </Button>
              </div>
            </form>
          ) : null}

          {locationsQuery.isLoading ? (
            <LoadingSkeleton rows={2} label="Loading storage locations" />
          ) : locationsQuery.error ? (
            <ErrorState
              title="Unable to load storage locations"
              message={getErrorMessage(locationsQuery.error)}
              onRetry={() => void locationsQuery.refetch()}
            />
          ) : locations.length === 0 ? (
            <EmptyState
              title="No storage locations yet"
              description="Add storage locations like Kitchen Fridge or Pantry to organize your household inventory."
            />
          ) : (
            <ul className="divide-y divide-border">
              {locations.map((loc) => (
                <li
                  key={loc.id}
                  className="flex flex-wrap items-center justify-between gap-3 py-3 first:pt-0 last:pb-0"
                >
                  <div className="min-w-0 flex-1">
                    <div className="flex flex-wrap items-center gap-2">
                      <p className="text-sm font-semibold text-text-primary">{loc.name}</p>
                      <span className="rounded bg-background px-2 py-0.5 text-xs font-medium text-text-secondary">
                        {STORAGE_LOCATION_TYPE_LABELS[loc.storage_type]}
                      </span>
                      {loc.archived_at ? (
                        <span className="rounded border border-warning/40 bg-[#FEF7EC] px-2 py-0.5 font-mono text-[11px] font-semibold text-[#8F550C]">
                          ARCHIVED
                        </span>
                      ) : null}
                    </div>
                  </div>

                  {!loc.archived_at && !isArchived ? (
                    <div className="flex items-center gap-2">
                      <Button
                        variant="secondary"
                        size="sm"
                        aria-label={`Edit ${loc.name}`}
                        onClick={() => setEditingLocation(loc)}
                      >
                        <Edit3 className="h-3.5 w-3.5" aria-hidden="true" />
                        <span>Edit</span>
                      </Button>
                      <Button
                        variant="ghost"
                        size="sm"
                        aria-label={`Archive ${loc.name}`}
                        onClick={() => setLocationToArchive(loc)}
                        className="text-text-secondary hover:text-error"
                      >
                        <Trash2 className="h-3.5 w-3.5" aria-hidden="true" />
                        <span>Archive</span>
                      </Button>
                    </div>
                  ) : null}
                </li>
              ))}
            </ul>
          )}
        </CardContent>
      </Card>

      {/* Modals */}
      <Modal
        isOpen={archiveModalOpen}
        onClose={() => setArchiveModalOpen(false)}
        title={`Archive "${household.name}"?`}
        description="Archiving preserves historical inventory and transaction records, and hides this household from active workspaces."
      >
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={() => setArchiveModalOpen(false)}>
            Cancel
          </Button>
          <Button
            variant="destructive"
            isLoading={archiveHousehold.isPending}
            loadingLabel="Archiving..."
            onClick={() => void handleArchiveHousehold()}
          >
            Confirm Archive
          </Button>
        </div>
      </Modal>

      <Modal
        isOpen={Boolean(memberToRemove)}
        onClose={() => setMemberToRemove(null)}
        title="Remove Household Member"
        description={
          memberToRemove
            ? `Remove ${memberToRemove.display_name || memberToRemove.email || 'this member'} from "${household.name}"? They will lose access to this household's inventory and analytics.`
            : undefined
        }
      >
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={() => setMemberToRemove(null)}>
            Cancel
          </Button>
          <Button
            variant="destructive"
            isLoading={removeMember.isPending}
            loadingLabel="Removing..."
            onClick={() => void handleConfirmRemoveMember()}
          >
            Remove Member
          </Button>
        </div>
      </Modal>

      <Modal
        isOpen={Boolean(transferTarget)}
        onClose={() => setTransferTarget(null)}
        title="Transfer Household Ownership"
        description={
          transferTarget
            ? `Transfer primary ownership of "${household.name}" to ${transferTarget.display_name || transferTarget.email || 'this member'}?`
            : undefined
        }
      >
        <div className="space-y-4">
          <p className="text-xs text-text-secondary">
            Ownership transfer is executed atomically. The selected member will become an Owner
            with full administrative permissions.
          </p>
          <div className="flex justify-end gap-2">
            <Button variant="secondary" onClick={() => setTransferTarget(null)}>
              Cancel
            </Button>
            <Button
              isLoading={transferOwnership.isPending}
              loadingLabel="Transferring..."
              onClick={() => void handleConfirmTransferOwnership()}
            >
              Confirm Transfer
            </Button>
          </div>
        </div>
      </Modal>

      <Modal
        isOpen={Boolean(editingLocation)}
        onClose={() => setEditingLocation(null)}
        title="Edit Storage Location"
      >
        <form
          onSubmit={editLocationForm.handleSubmit(handleSaveLocationEdit)}
          className="space-y-4"
          noValidate
        >
          <FormField
            id="edit-location-name"
            label="Location Name"
            required
            error={editLocationForm.formState.errors.name?.message}
          >
            <Input
              id="edit-location-name"
              hasError={Boolean(editLocationForm.formState.errors.name)}
              {...editLocationForm.register('name')}
            />
          </FormField>
          <FormField
            id="edit-location-type"
            label="Storage Type"
            required
            error={editLocationForm.formState.errors.storage_type?.message}
          >
            <Select
              id="edit-location-type"
              hasError={Boolean(editLocationForm.formState.errors.storage_type)}
              {...editLocationForm.register('storage_type')}
            >
              {STORAGE_LOCATION_TYPES.map((t) => (
                <option key={t} value={t}>
                  {STORAGE_LOCATION_TYPE_LABELS[t]}
                </option>
              ))}
            </Select>
          </FormField>
          <div className="flex justify-end gap-2 pt-2">
            <Button variant="secondary" onClick={() => setEditingLocation(null)}>
              Cancel
            </Button>
            <Button
              type="submit"
              isLoading={updateLocation.isPending}
              loadingLabel="Saving..."
            >
              Save Location
            </Button>
          </div>
        </form>
      </Modal>

      <Modal
        isOpen={Boolean(locationToArchive)}
        onClose={() => setLocationToArchive(null)}
        title="Archive Storage Location"
        description={
          locationToArchive
            ? `Archive "${locationToArchive.name}"? Existing inventory items keep their historical association, but it will no longer appear for new items.`
            : undefined
        }
      >
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={() => setLocationToArchive(null)}>
            Cancel
          </Button>
          <Button
            variant="destructive"
            isLoading={archiveLocation.isPending}
            loadingLabel="Archiving..."
            onClick={() => void handleConfirmArchiveLocation()}
          >
            Archive Location
          </Button>
        </div>
      </Modal>
    </div>
  );
}
