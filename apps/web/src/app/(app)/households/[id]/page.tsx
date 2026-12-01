'use client';

import React from 'react';
import Link from 'next/link';
import { useParams, useRouter } from 'next/navigation';
import { ArrowLeft } from 'lucide-react';
import { useHouseholdDetail } from '@/lib/api/hooks';
import { ApiError, getErrorMessage } from '@/lib/api/errors';
import { HouseholdManagementPanel } from '@/components/households/HouseholdManagementPanel';
import { ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';

export default function HouseholdDetailPage() {
  const params = useParams<{ id: string }>();
  const router = useRouter();
  const householdId = params.id ? decodeURIComponent(params.id) : '';

  const detailQuery = useHouseholdDetail(householdId || null);

  if (detailQuery.isLoading) {
    return (
      <div className="space-y-4">
        <LoadingSkeleton rows={4} label="Loading household details" />
      </div>
    );
  }

  if (detailQuery.error) {
    const isForbidden = detailQuery.error instanceof ApiError && detailQuery.error.status === 403;
    const isNotFound = detailQuery.error instanceof ApiError && detailQuery.error.status === 404;
    return (
      <div className="space-y-4">
        <Link
          href="/households"
          className="inline-flex items-center gap-1.5 text-xs font-medium text-text-secondary hover:text-primary"
        >
          <ArrowLeft className="h-3.5 w-3.5" aria-hidden="true" />
          <span>Back to Households</span>
        </Link>
        <ErrorState
          title={
            isForbidden
              ? 'Access restricted'
              : isNotFound
                ? 'Household not found'
                : 'Unable to load household'
          }
          message={getErrorMessage(detailQuery.error)}
          isForbidden={isForbidden}
          onRetry={isNotFound ? undefined : () => void detailQuery.refetch()}
        />
      </div>
    );
  }

  const household = detailQuery.data?.data;
  if (!household) {
    return (
      <ErrorState
        title="Household unavailable"
        message="This household could not be loaded."
      />
    );
  }

  return (
    <div className="space-y-6">
      <div>
        <Link
          href="/households"
          className="inline-flex items-center gap-1.5 text-xs font-medium text-text-secondary hover:text-primary"
        >
          <ArrowLeft className="h-3.5 w-3.5" aria-hidden="true" />
          <span>Back to Households</span>
        </Link>
        <h1 className="mt-2 font-display text-2xl font-bold tracking-tight text-text-primary sm:text-3xl">
          {household.name}
        </h1>
      </div>

      <HouseholdManagementPanel
        household={household}
        onArchived={() => router.replace('/households')}
      />
    </div>
  );
}
