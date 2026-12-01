'use client';

import React, { useEffect, useRef, useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { Check, ChevronDown, Home, Plus, Ticket } from 'lucide-react';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { useHousehold, useToast } from '@/lib/providers/AppProviders';
import { useCreateHousehold } from '@/lib/api/hooks';
import { getErrorMessage } from '@/lib/api/errors';
import { createHouseholdSchema } from '@/lib/validation/schemas';
import { Modal } from '@/components/ui/Modal';
import { FormField, Input } from '@/components/ui/Field';
import { Button } from '@/components/ui/Button';

type CreateHouseholdValues = {
  name: string;
  timezone: string;
};

export function HouseholdSwitcher() {
  const router = useRouter();
  const { households, activeHousehold, activeHouseholdId, switchHousehold } = useHousehold();
  const { pushToast } = useToast();
  const createHousehold = useCreateHousehold();

  const [menuOpen, setMenuOpen] = useState(false);
  const [createOpen, setCreateOpen] = useState(false);
  const [joinOpen, setJoinOpen] = useState(false);
  const [inviteToken, setInviteToken] = useState('');
  const [joinError, setJoinError] = useState('');
  const containerRef = useRef<HTMLDivElement>(null);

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
    if (!menuOpen) return;
    const onPointerDown = (e: MouseEvent) => {
      if (containerRef.current && !containerRef.current.contains(e.target as Node)) {
        setMenuOpen(false);
      }
    };
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        setMenuOpen(false);
      }
    };
    document.addEventListener('mousedown', onPointerDown);
    window.addEventListener('keydown', onKeyDown);
    return () => {
      document.removeEventListener('mousedown', onPointerDown);
      window.removeEventListener('keydown', onKeyDown);
    };
  }, [menuOpen]);

  const onCreateSubmit = async (values: CreateHouseholdValues) => {
    try {
      const res = await createHousehold.mutateAsync(values);
      switchHousehold(res.data.id);
      pushToast({
        title: 'Household created',
        description: `Switched active context to ${res.data.name}.`,
        variant: 'success',
      });
      setCreateOpen(false);
      reset({ name: '', timezone: detectedTimezone });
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
    const cleaned = inviteToken.trim();
    if (cleaned.length < 8) {
      setJoinError('Please paste a valid invitation token or link.');
      return;
    }
    const tokenMatch = /\/invitations\/([^/?#]+)/.exec(cleaned);
    const extracted = tokenMatch?.[1] ?? cleaned;
    setJoinError('');
    setJoinOpen(false);
    setInviteToken('');
    router.push(`/invitations/${encodeURIComponent(extracted)}`);
  };

  return (
    <>
      <div ref={containerRef} className="relative">
        <button
          type="button"
          onClick={() => setMenuOpen((prev) => !prev)}
          aria-expanded={menuOpen}
          aria-haspopup="menu"
          aria-label={
            activeHousehold
              ? `Active household: ${activeHousehold.name}. Switch household`
              : 'Select active household'
          }
          className="inline-flex max-w-[240px] items-center gap-2 rounded-control border border-border bg-surface px-3 py-1.5 text-left text-sm font-medium text-text-primary shadow-card transition-colors hover:bg-background"
        >
          <Home className="h-4 w-4 shrink-0 text-primary" aria-hidden="true" />
          <span className="truncate">
            {activeHousehold ? activeHousehold.name : 'No Household'}
          </span>
          {activeHousehold?.my_role ? (
            <span className="hidden rounded bg-background px-1.5 py-0.5 font-mono text-[10px] font-semibold uppercase text-text-secondary sm:inline-block">
              {activeHousehold.my_role}
            </span>
          ) : null}
          <ChevronDown className="h-4 w-4 shrink-0 text-text-secondary" aria-hidden="true" />
        </button>

        {menuOpen ? (
          <div
            role="menu"
            aria-label="Household switcher"
            className="absolute left-0 z-40 mt-2 w-72 rounded-card border border-border bg-surface p-2 shadow-popover"
          >
            <div className="px-2.5 py-1.5 text-xs font-semibold uppercase tracking-wider text-text-secondary">
              Your Households
            </div>
            {households.length === 0 ? (
              <p className="px-2.5 py-2 text-xs text-text-secondary">
                You do not belong to any active households yet.
              </p>
            ) : (
              <div className="max-h-56 space-y-1 overflow-y-auto">
                {households.map((household) => {
                  const isActive = household.id === activeHouseholdId;
                  return (
                    <button
                      key={household.id}
                      type="button"
                      role="menuitemradio"
                      aria-checked={isActive}
                      onClick={() => {
                        switchHousehold(household.id);
                        setMenuOpen(false);
                        pushToast({
                          title: 'Household switched',
                          description: `Now viewing ${household.name}.`,
                          variant: 'info',
                        });
                      }}
                      className={`flex w-full items-center justify-between gap-2 rounded-control-sm px-2.5 py-2 text-left text-sm transition-colors ${
                        isActive
                          ? 'bg-[#EAF1EC] font-semibold text-primary'
                          : 'text-text-primary hover:bg-background'
                      }`}
                    >
                      <div className="min-w-0 flex-1">
                        <p className="truncate">{household.name}</p>
                        <p className="text-[11px] font-normal text-text-secondary">
                          {household.my_role ?? 'MEMBER'} · {household.timezone}
                        </p>
                      </div>
                      {isActive ? (
                        <Check className="h-4 w-4 shrink-0 text-primary" aria-hidden="true" />
                      ) : null}
                    </button>
                  );
                })}
              </div>
            )}

            <div className="my-2 border-t border-border" />

            <div className="space-y-1">
              <button
                type="button"
                role="menuitem"
                onClick={() => {
                  setMenuOpen(false);
                  setCreateOpen(true);
                }}
                className="flex w-full items-center gap-2 rounded-control-sm px-2.5 py-2 text-left text-sm font-medium text-text-primary hover:bg-background"
              >
                <Plus className="h-4 w-4 text-primary" aria-hidden="true" />
                <span>Create new household</span>
              </button>
              <button
                type="button"
                role="menuitem"
                onClick={() => {
                  setMenuOpen(false);
                  setJoinOpen(true);
                }}
                className="flex w-full items-center gap-2 rounded-control-sm px-2.5 py-2 text-left text-sm font-medium text-text-primary hover:bg-background"
              >
                <Ticket className="h-4 w-4 text-primary" aria-hidden="true" />
                <span>Join via invitation token</span>
              </button>
              <Link
                href="/households"
                role="menuitem"
                onClick={() => setMenuOpen(false)}
                className="block rounded-control-sm px-2.5 py-2 text-sm font-medium text-primary hover:bg-background"
              >
                Manage households
              </Link>
            </div>
          </div>
        ) : null}
      </div>

      <Modal
        isOpen={createOpen}
        onClose={() => setCreateOpen(false)}
        title="Create Household"
        description="Start a new shared pantry space. Switching households changes context without moving existing items."
      >
        <form onSubmit={handleSubmit(onCreateSubmit)} className="space-y-4">
          <FormField
            id="switcher-household-name"
            label="Household Name"
            required
            error={errors.name?.message}
          >
            <Input
              id="switcher-household-name"
              placeholder="e.g., Home Kitchen"
              hasError={Boolean(errors.name)}
              {...register('name')}
            />
          </FormField>
          <FormField
            id="switcher-household-timezone"
            label="Timezone"
            required
            hint="Used for expiry evaluation and analytics date boundaries."
            error={errors.timezone?.message}
          >
            <Input
              id="switcher-household-timezone"
              placeholder="UTC"
              hasError={Boolean(errors.timezone)}
              {...register('timezone')}
            />
          </FormField>
          <div className="flex justify-end gap-2 pt-2">
            <Button variant="secondary" onClick={() => setCreateOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" isLoading={createHousehold.isPending} loadingLabel="Creating...">
              Create Household
            </Button>
          </div>
        </form>
      </Modal>

      <Modal
        isOpen={joinOpen}
        onClose={() => setJoinOpen(false)}
        title="Join a Household"
        description="Paste the invitation token or full invitation link sent by a household owner."
      >
        <form onSubmit={handleJoinSubmit} className="space-y-4">
          <FormField
            id="switcher-invite-token"
            label="Invitation Token or Link"
            required
            error={joinError}
          >
            <Input
              id="switcher-invite-token"
              value={inviteToken}
              onChange={(e) => setInviteToken(e.target.value)}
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
    </>
  );
}
