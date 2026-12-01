'use client';

import React, { useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { Check, ExternalLink, Home, Plus, Ticket } from 'lucide-react';
import { useCreateHousehold } from '@/lib/api/hooks';
import { getErrorMessage } from '@/lib/api/errors';
import { useHousehold, useToast } from '@/lib/providers/AppProviders';
import { createHouseholdSchema } from '@/lib/validation/schemas';
import { HouseholdManagementPanel } from '@/components/households/HouseholdManagementPanel';
import { Button } from '@/components/ui/Button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';
import { FormField, Input } from '@/components/ui/Field';
import { Modal } from '@/components/ui/Modal';
import { EmptyState, ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';

interface CreateHouseholdValues {
  name: string;
  timezone: string;
}

export default function HouseholdsPage() {
  const router = useRouter();
  const {
    households,
    activeHouseholdId,
    isLoading,
    error,
    switchHousehold,
    refetchHouseholds,
  } = useHousehold();
  const { pushToast } = useToast();
  const createHousehold = useCreateHousehold();

  const [selectedHouseholdId, setSelectedHouseholdId] = useState<string | null>(activeHouseholdId);
  const [createOpen, setCreateOpen] = useState(false);
  const [joinOpen, setJoinOpen] = useState(false);
  const [joinToken, setJoinToken] = useState('');
  const [joinError, setJoinError] = useState('');

  const detectedTimezone =
    typeof Intl !== 'undefined'
      ? Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC'
      : 'UTC';

  const {
    register,
    handleSubmit,
    reset,
    formState: { errors },
  } = useForm<CreateHouseholdValues>({
    resolver: zodResolver(createHouseholdSchema),
    defaultValues: {
      name: '',
      timezone: detectedTimezone,
    },
  });

  useEffect(() => {
    if (households.length === 0) {
      setSelectedHouseholdId(null);
      return;
    }
    if (selectedHouseholdId && households.some((h) => h.id === selectedHouseholdId)) {
      return;
    }
    if (activeHouseholdId && households.some((h) => h.id === activeHouseholdId)) {
      setSelectedHouseholdId(activeHouseholdId);
      return;
    }
    setSelectedHouseholdId(households[0]?.id ?? null);
  }, [households, activeHouseholdId, selectedHouseholdId]);

  const selectedHousehold = useMemo(
    () => households.find((h) => h.id === selectedHouseholdId) ?? null,
    [households, selectedHouseholdId],
  );

  const onCreateSubmit = async (values: CreateHouseholdValues) => {
    try {
      const res = await createHousehold.mutateAsync({
        name: values.name.trim(),
        timezone: values.timezone.trim(),
      });
      switchHousehold(res.data.id);
      setSelectedHouseholdId(res.data.id);
      setCreateOpen(false);
      reset({ name: '', timezone: detectedTimezone });
      pushToast({
        title: 'Household created',
        description: `Created "${res.data.name}" and switched active context.`,
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Unable to create household',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleJoinSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const cleaned = joinToken.trim();
    if (cleaned.length < 8) {
      setJoinError('Please enter a valid invitation token or link.');
      return;
    }
    const tokenMatch = /\/invitations\/([^/?#]+)/.exec(cleaned);
    const extracted = tokenMatch?.[1] ?? cleaned;
    setJoinError('');
    setJoinOpen(false);
    setJoinToken('');
    router.push(`/invitations/${encodeURIComponent(extracted)}`);
  };

  if (isLoading) {
    return (
      <div className="space-y-6">
        <LoadingSkeleton rows={4} label="Loading households" />
      </div>
    );
  }

  if (error) {
    return (
      <ErrorState
        title="Unable to load households"
        message={getErrorMessage(error)}
        onRetry={() => void refetchHouseholds()}
      />
    );
  }

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div>
          <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">
            Household & Collaboration
          </p>
          <h1 className="mt-1 font-display text-2xl font-bold tracking-tight text-text-primary sm:text-3xl">
            Households
          </h1>
          <p className="mt-1 text-sm text-text-secondary">
            Switch your active household workspace, manage members and invitations, and configure
            storage locations.
          </p>
        </div>

        <div className="flex flex-wrap gap-2">
          <Button variant="secondary" onClick={() => setJoinOpen(true)}>
            <Ticket className="h-4 w-4 text-primary" aria-hidden="true" />
            <span>Join via Invitation</span>
          </Button>
          <Button onClick={() => setCreateOpen(true)}>
            <Plus className="h-4 w-4" aria-hidden="true" />
            <span>Create Household</span>
          </Button>
        </div>
      </div>

      {households.length === 0 ? (
        <EmptyState
          icon={<Home className="h-8 w-8" aria-hidden="true" />}
          title="No active households yet"
          description="Create your first household or accept an invitation from an existing household Owner."
          action={
            <>
              <Button onClick={() => setCreateOpen(true)}>
                <Plus className="h-4 w-4" aria-hidden="true" />
                <span>Create Household</span>
              </Button>
              <Button variant="secondary" onClick={() => setJoinOpen(true)}>
                <Ticket className="h-4 w-4" aria-hidden="true" />
                <span>Join via Invitation</span>
              </Button>
            </>
          }
        />
      ) : (
        <>
          <Card>
            <CardHeader>
              <CardTitle>Your Households ({households.length})</CardTitle>
              <CardDescription>
                Select a household to inspect its details, members, invitations, and storage
                locations.
              </CardDescription>
            </CardHeader>
            <CardContent>
              <div className="grid grid-cols-1 gap-3 md:grid-cols-2 lg:grid-cols-3">
                {households.map((household) => {
                  const isActive = household.id === activeHouseholdId;
                  const isSelected = household.id === selectedHousehold?.id;
                  return (
                    <div
                      key={household.id}
                      className={`flex flex-col justify-between gap-3 rounded-card border p-4 transition-colors ${
                        isSelected
                          ? 'border-primary bg-[#EAF1EC]/50'
                          : 'border-border bg-surface hover:bg-background/60'
                      }`}
                    >
                      <div>
                        <div className="flex items-start justify-between gap-2">
                          <h3 className="font-display text-base font-semibold text-text-primary">
                            {household.name}
                          </h3>
                          <span className="rounded-control-sm border border-border bg-background px-2 py-0.5 font-mono text-[11px] font-semibold uppercase text-text-secondary">
                            {household.my_role ?? 'MEMBER'}
                          </span>
                        </div>
                        <p className="mt-1 text-xs text-text-secondary">
                          <span className="font-mono">{household.timezone}</span>
                          {typeof household.member_count === 'number'
                            ? ` · ${household.member_count} member${household.member_count === 1 ? '' : 's'}`
                            : ''}
                        </p>
                      </div>

                      <div className="flex flex-wrap items-center justify-between gap-2 border-t border-border pt-3">
                        <div className="flex items-center gap-2">
                          {isActive ? (
                            <span className="inline-flex items-center gap-1 rounded-control-sm border border-success/40 bg-[#EEF7F2] px-2 py-1 text-xs font-semibold text-[#1D593A]">
                              <Check className="h-3.5 w-3.5" aria-hidden="true" />
                              <span>Active</span>
                            </span>
                          ) : (
                            <Button
                              variant="secondary"
                              size="sm"
                              onClick={() => {
                                switchHousehold(household.id);
                                setSelectedHouseholdId(household.id);
                                pushToast({
                                  title: 'Household switched',
                                  description: `Now viewing ${household.name}.`,
                                  variant: 'info',
                                });
                              }}
                            >
                              Switch Active
                            </Button>
                          )}
                        </div>

                        <div className="flex items-center gap-2">
                          <Button
                            variant={isSelected ? 'primary' : 'ghost'}
                            size="sm"
                            onClick={() => setSelectedHouseholdId(household.id)}
                          >
                            {isSelected ? 'Managing' : 'Manage'}
                          </Button>
                          <Link
                            href={`/households/${household.id}`}
                            aria-label={`Open ${household.name} detail page`}
                            className="inline-flex h-8 w-8 items-center justify-center rounded-control-sm border border-border bg-surface text-text-secondary hover:bg-background hover:text-primary"
                          >
                            <ExternalLink className="h-3.5 w-3.5" aria-hidden="true" />
                          </Link>
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>
            </CardContent>
          </Card>

          {selectedHousehold ? (
            <HouseholdManagementPanel
              household={selectedHousehold}
              onArchived={(archivedId) => {
                if (selectedHouseholdId === archivedId) {
                  const next = households.find((h) => h.id !== archivedId);
                  setSelectedHouseholdId(next?.id ?? null);
                  if (next && activeHouseholdId === archivedId) {
                    switchHousehold(next.id);
                  }
                }
              }}
            />
          ) : null}
        </>
      )}

      {/* Create Household Modal */}
      <Modal
        isOpen={createOpen}
        onClose={() => setCreateOpen(false)}
        title="Create Household"
        description="Start a new shared pantry space. Inventory and analytics remain isolated per household."
      >
        <form onSubmit={handleSubmit(onCreateSubmit)} className="space-y-4" noValidate>
          <FormField
            id="create-household-name"
            label="Household Name"
            required
            error={errors.name?.message}
          >
            <Input
              id="create-household-name"
              placeholder="e.g., Family Kitchen"
              hasError={Boolean(errors.name)}
              {...register('name')}
            />
          </FormField>
          <FormField
            id="create-household-timezone"
            label="Timezone"
            required
            hint="Used for expiry evaluation and analytics date boundaries."
            error={errors.timezone?.message}
          >
            <Input
              id="create-household-timezone"
              placeholder="UTC"
              hasError={Boolean(errors.timezone)}
              {...register('timezone')}
            />
          </FormField>
          <div className="flex justify-end gap-2 pt-2">
            <Button variant="secondary" onClick={() => setCreateOpen(false)}>
              Cancel
            </Button>
            <Button
              type="submit"
              isLoading={createHousehold.isPending}
              loadingLabel="Creating..."
            >
              Create Household
            </Button>
          </div>
        </form>
      </Modal>

      {/* Join via Token Modal */}
      <Modal
        isOpen={joinOpen}
        onClose={() => setJoinOpen(false)}
        title="Join a Household"
        description="Paste an invitation token or invitation link shared by a household Owner."
      >
        <form onSubmit={handleJoinSubmit} className="space-y-4" noValidate>
          <FormField
            id="join-household-token"
            label="Invitation Token or Link"
            required
            error={joinError}
          >
            <Input
              id="join-household-token"
              value={joinToken}
              onChange={(e) => setJoinToken(e.target.value)}
              placeholder="Paste token or /invitations/..."
              hasError={Boolean(joinError)}
            />
          </FormField>
          <div className="flex justify-end gap-2 pt-2">
            <Button variant="secondary" onClick={() => setJoinOpen(false)}>
              Cancel
            </Button>
            <Button type="submit">Review Invitation</Button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
