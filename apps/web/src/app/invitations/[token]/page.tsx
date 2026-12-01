'use client';

import React, { useState } from 'react';
import Link from 'next/link';
import { useParams, useRouter } from 'next/navigation';
import { CheckCircle2, Home, XCircle } from 'lucide-react';
import { useQueryClient } from '@tanstack/react-query';
import { householdsApi } from '@/lib/api/endpoints';
import { getErrorMessage } from '@/lib/api/errors';
import { useAuth, useHousehold, useToast } from '@/lib/providers/AppProviders';
import { AuthShell } from '@/components/auth/AuthShell';
import { Button } from '@/components/ui/Button';
import { ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';

export default function InvitationAcceptancePage() {
  const params = useParams<{ token: string }>();
  const router = useRouter();
  const queryClient = useQueryClient();
  const token = decodeURIComponent(params.token ?? '');

  const { user, isAuthenticated, isLoading: authLoading } = useAuth();
  const { refetchHouseholds, switchHousehold } = useHousehold();
  const { pushToast } = useToast();

  const [isAccepting, setIsAccepting] = useState(false);
  const [isRejecting, setIsRejecting] = useState(false);
  const [errorMessage, setErrorMessage] = useState('');
  const [declined, setDeclined] = useState(false);

  const handleAccept = async () => {
    setErrorMessage('');
    setIsAccepting(true);
    try {
      const res = await householdsApi.acceptInvitation(token);
      await queryClient.invalidateQueries({ queryKey: ['households'] });
      await refetchHouseholds();
      switchHousehold(res.data.household_id);
      pushToast({
        title: 'Joined household',
        description: 'Invitation accepted. Switched to your new household.',
        variant: 'success',
      });
      router.replace('/dashboard');
    } catch (err) {
      setErrorMessage(
        getErrorMessage(
          err,
          'Unable to accept this invitation. It may be expired, revoked, or intended for another email address.',
        ),
      );
    } finally {
      setIsAccepting(false);
    }
  };

  const handleReject = async () => {
    setErrorMessage('');
    setIsRejecting(true);
    try {
      await householdsApi.rejectInvitation(token);
      setDeclined(true);
      pushToast({
        title: 'Invitation declined',
        description: 'You declined the household invitation.',
        variant: 'info',
      });
    } catch (err) {
      setErrorMessage(getErrorMessage(err, 'Unable to decline this invitation.'));
    } finally {
      setIsRejecting(false);
    }
  };

  const nextUrl = `/invitations/${encodeURIComponent(token)}`;

  return (
    <AuthShell
      title="Household Invitation"
      description="Review and respond to a shared Freshly household invitation."
      footer={
        <p>
          <Link
            href={isAuthenticated ? '/households' : '/'}
            className="font-semibold text-primary hover:underline"
          >
            {isAuthenticated ? 'Manage my households' : 'Back to Freshly home'}
          </Link>
        </p>
      }
    >
      {authLoading ? (
        <LoadingSkeleton rows={3} label="Checking authentication state" />
      ) : !isAuthenticated ? (
        <div className="space-y-4">
          <div className="rounded-control border border-border bg-background p-4 text-sm text-text-primary">
            <p className="font-semibold">Sign in required</p>
            <p className="mt-1 text-xs text-text-secondary">
              Please sign in or create an account with the invited email address to accept or
              decline this household invitation.
            </p>
          </div>
          <div className="flex flex-col gap-2.5 sm:flex-row">
            <Link
              href={`/login?next=${encodeURIComponent(nextUrl)}`}
              className="inline-flex h-10 flex-1 items-center justify-center rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
            >
              Sign in to accept
            </Link>
            <Link
              href={`/register?next=${encodeURIComponent(nextUrl)}`}
              className="inline-flex h-10 flex-1 items-center justify-center rounded-control border border-border bg-surface px-4 text-sm font-medium text-text-primary hover:bg-background"
            >
              Create account
            </Link>
          </div>
        </div>
      ) : declined ? (
        <div
          role="status"
          className="space-y-4 rounded-card border border-border bg-background p-4 text-sm"
        >
          <div className="flex items-start gap-2.5">
            <XCircle className="mt-0.5 h-5 w-5 shrink-0 text-text-secondary" aria-hidden="true" />
            <div>
              <p className="font-semibold text-text-primary">Invitation declined</p>
              <p className="mt-1 text-xs text-text-secondary">
                No household membership was added to your account.
              </p>
            </div>
          </div>
          <Link
            href="/dashboard"
            className="inline-flex h-10 w-full items-center justify-center rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
          >
            Return to Dashboard
          </Link>
        </div>
      ) : (
        <div className="space-y-4">
          {errorMessage ? (
            <ErrorState title="Invitation action failed" message={errorMessage} />
          ) : null}

          <div className="rounded-control border border-border bg-background p-4 text-sm">
            <div className="flex items-start gap-2.5">
              <Home className="mt-0.5 h-5 w-5 shrink-0 text-primary" aria-hidden="true" />
              <div className="min-w-0 flex-1 space-y-1">
                <p className="font-semibold text-text-primary">
                  Signed in as {user?.display_name} ({user?.email})
                </p>
                <p className="text-xs text-text-secondary">
                  Accepting adds you to the invited household with isolated inventory, expiry
                  alerts, and analytics.
                </p>
                <p className="truncate pt-1 font-mono text-[11px] text-text-secondary">
                  Token: {token}
                </p>
              </div>
            </div>
          </div>

          <div className="flex flex-col gap-2.5 sm:flex-row">
            <Button
              type="button"
              className="flex-1"
              onClick={() => void handleAccept()}
              isLoading={isAccepting}
              loadingLabel="Accepting..."
              disabled={isRejecting}
            >
              <CheckCircle2 className="h-4 w-4" aria-hidden="true" />
              <span>Accept Invitation</span>
            </Button>
            <Button
              type="button"
              variant="secondary"
              className="flex-1"
              onClick={() => void handleReject()}
              isLoading={isRejecting}
              loadingLabel="Declining..."
              disabled={isAccepting}
            >
              Decline
            </Button>
          </div>
        </div>
      )}
    </AuthShell>
  );
}
