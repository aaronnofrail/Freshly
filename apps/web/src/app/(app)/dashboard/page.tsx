'use client';

import React, { useMemo, useState } from 'react';
import Link from 'next/link';
import {
  AlertCircle,
  ArrowRight,
  CalendarCheck2,
  Camera,
  Clock,
  HelpCircle,
  Package,
  Plus,
  Utensils,
} from 'lucide-react';
import type { InventoryItem } from '@/lib/api/types';
import {
  useHouseholdExpiryPriorities,
  useInventoryList,
  usePlannerRecommendations,
} from '@/lib/api/hooks';
import { getErrorMessage } from '@/lib/api/errors';
import { useAuth, useHousehold } from '@/lib/providers/AppProviders';
import { PACKAGE_DATE_TYPE_LABELS, formatDateOnly } from '@/lib/utils/format';
import { Button } from '@/components/ui/Button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';
import { StatusBadge } from '@/components/ui/StatusBadge';
import {
  EmptyState,
  ErrorState,
  FoodSafetyDisclaimer,
  LoadingSkeleton,
} from '@/components/ui/StateFeedback';
import {
  ConsumeModal,
  WasteModal,
  toActionTarget,
  type ItemActionTarget,
} from '@/components/inventory/InventoryActionModals';

export default function DashboardPage() {
  const { user } = useAuth();
  const { activeHousehold, activeHouseholdId, isLoading: householdsLoading } = useHousehold();

  const prioritiesQuery = useHouseholdExpiryPriorities(activeHouseholdId, 'ACTIVE');
  const recentQuery = useInventoryList(activeHouseholdId, {
    status: 'ACTIVE',
    sort: 'created_at',
    order: 'desc',
    limit: 6,
  });
  const plannerQuery = usePlannerRecommendations(activeHouseholdId, { limit: 4 });

  const [consumeTarget, setConsumeTarget] = useState<ItemActionTarget | null>(null);
  const [wasteTarget, setWasteTarget] = useState<ItemActionTarget | null>(null);

  const summary = prioritiesQuery.data?.data?.summary;
  const urgentItems = useMemo(
    () => prioritiesQuery.data?.data?.urgent_attention ?? [],
    [prioritiesQuery.data],
  );
  const soonItems = useMemo(
    () => prioritiesQuery.data?.data?.consume_soon ?? [],
    [prioritiesQuery.data],
  );
  const unknownItems = prioritiesQuery.data?.data?.unknown ?? [];
  const unevaluatedItems = prioritiesQuery.data?.data?.unevaluated ?? [];

  const totalActiveCount = useMemo(() => {
    if (!summary) return recentQuery.data?.meta?.pagination?.total_items ?? 0;
    return (
      summary.urgent_attention +
      summary.consume_soon +
      summary.normal +
      summary.unknown +
      summary.unevaluated
    );
  }, [summary, recentQuery.data?.meta?.pagination?.total_items]);

  const attentionItems: InventoryItem[] = useMemo(
    () => [...urgentItems, ...soonItems].slice(0, 8),
    [urgentItems, soonItems],
  );

  const recentItems = recentQuery.data?.data ?? [];
  const recommendations = plannerQuery.data?.data?.recommendations ?? [];

  if (householdsLoading || (activeHouseholdId && prioritiesQuery.isLoading && recentQuery.isLoading)) {
    return (
      <div className="space-y-6">
        <LoadingSkeleton rows={4} label="Loading household dashboard" />
      </div>
    );
  }

  if (!activeHouseholdId || !activeHousehold) {
    return (
      <EmptyState
        title="No active household selected"
        description="Create or select a household to view your pantry dashboard."
        action={
          <Link
            href="/households"
            className="inline-flex h-10 items-center rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
          >
            Open Households
          </Link>
        }
      />
    );
  }

  if (prioritiesQuery.error && recentQuery.error) {
    return (
      <ErrorState
        title="Unable to load dashboard"
        message={getErrorMessage(prioritiesQuery.error ?? recentQuery.error)}
        onRetry={() => {
          void prioritiesQuery.refetch();
          void recentQuery.refetch();
        }}
      />
    );
  }

  const isFirstUseEmpty =
    !prioritiesQuery.isLoading && !recentQuery.isLoading && totalActiveCount === 0;

  return (
    <div className="space-y-6">
      {/* Page Header */}
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div>
          <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">
            {activeHousehold.name} · {activeHousehold.timezone}
          </p>
          <h1 className="mt-1 font-display text-2xl font-bold tracking-tight text-text-primary sm:text-3xl">
            Welcome back{user?.display_name ? `, ${user.display_name}` : ''}
          </h1>
          <p className="mt-1 text-sm text-text-secondary">
            Here is what needs attention in your household pantry today.
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2.5">
          <Link
            href="/scans"
            className="inline-flex h-10 items-center gap-2 rounded-control border border-border bg-surface px-4 text-sm font-medium text-text-primary hover:bg-background"
          >
            <Camera className="h-4 w-4 text-primary" aria-hidden="true" />
            <span>Scan Food</span>
          </Link>
          <Link
            href="/inventory/new"
            className="inline-flex h-10 items-center gap-2 rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
          >
            <Plus className="h-4 w-4" aria-hidden="true" />
            <span>Add Item</span>
          </Link>
        </div>
      </div>

      {isFirstUseEmpty ? (
        <EmptyState
          icon={<Package className="h-10 w-10 text-primary" aria-hidden="true" />}
          title="Your household pantry is empty"
          description="No active inventory has been recorded for this household yet. Add your first food item manually or scan a package label to start tracking expiry priorities."
          action={
            <>
              <Link
                href="/inventory/new"
                className="inline-flex h-10 items-center gap-2 rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
              >
                <Plus className="h-4 w-4" aria-hidden="true" />
                <span>Add Item Manually</span>
              </Link>
              <Link
                href="/scans"
                className="inline-flex h-10 items-center gap-2 rounded-control border border-border bg-surface px-4 text-sm font-medium text-text-primary hover:bg-background"
              >
                <Camera className="h-4 w-4 text-primary" aria-hidden="true" />
                <span>Scan Food Package</span>
              </Link>
            </>
          }
        />
      ) : (
        <>
          {/* Summary KPI Cards */}
          <section aria-label="Inventory summary" className="grid grid-cols-2 gap-4 lg:grid-cols-4">
            <Card>
              <CardContent className="p-4">
                <div className="flex items-center justify-between text-text-secondary">
                  <span className="text-xs font-semibold uppercase tracking-wider">
                    Active Batches
                  </span>
                  <Package className="h-4 w-4 text-primary" aria-hidden="true" />
                </div>
                <p className="mt-2 font-display text-2xl font-bold text-text-primary tabular-nums">
                  {totalActiveCount}
                </p>
                <Link
                  href="/inventory"
                  className="mt-1 inline-flex items-center gap-1 text-xs font-medium text-primary hover:underline"
                >
                  <span>Browse inventory</span>
                  <ArrowRight className="h-3 w-3" aria-hidden="true" />
                </Link>
              </CardContent>
            </Card>

            <Card>
              <CardContent className="p-4">
                <div className="flex items-center justify-between text-[#942F27]">
                  <span className="text-xs font-semibold uppercase tracking-wider">
                    Urgent Attention
                  </span>
                  <AlertCircle className="h-4 w-4 text-error" aria-hidden="true" />
                </div>
                <p className="mt-2 font-display text-2xl font-bold text-text-primary tabular-nums">
                  {summary?.urgent_attention ?? urgentItems.length}
                </p>
                <p className="mt-1 text-xs text-text-secondary">
                  Immediate review recommended
                </p>
              </CardContent>
            </Card>

            <Card>
              <CardContent className="p-4">
                <div className="flex items-center justify-between text-[#8F550C]">
                  <span className="text-xs font-semibold uppercase tracking-wider">
                    Consume Soon
                  </span>
                  <Clock className="h-4 w-4 text-warning" aria-hidden="true" />
                </div>
                <p className="mt-2 font-display text-2xl font-bold text-text-primary tabular-nums">
                  {summary?.consume_soon ?? soonItems.length}
                </p>
                <p className="mt-1 text-xs text-text-secondary">
                  Approaching target window
                </p>
              </CardContent>
            </Card>

            <Card>
              <CardContent className="p-4">
                <div className="flex items-center justify-between text-[#32546E]">
                  <span className="text-xs font-semibold uppercase tracking-wider">
                    Unknown / Pending
                  </span>
                  <HelpCircle className="h-4 w-4 text-info" aria-hidden="true" />
                </div>
                <p className="mt-2 font-display text-2xl font-bold text-text-primary tabular-nums">
                  {(summary?.unknown ?? unknownItems.length) +
                    (summary?.unevaluated ?? unevaluatedItems.length)}
                </p>
                <p className="mt-1 text-xs text-text-secondary">
                  Needs date or storage context
                </p>
              </CardContent>
            </Card>
          </section>

          {prioritiesQuery.error ? (
            <ErrorState
              title="Unable to load priority breakdown"
              message={getErrorMessage(prioritiesQuery.error)}
              onRetry={() => void prioritiesQuery.refetch()}
            />
          ) : null}

          <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
            {/* Priority Inventory */}
            <Card className="lg:col-span-2">
              <CardHeader className="flex flex-wrap items-center justify-between gap-2">
                <div>
                  <CardTitle>Needs Attention Today</CardTitle>
                  <CardDescription>
                    Urgent and Consume Soon items ordered by deterministic priority rules.
                  </CardDescription>
                </div>
                <Link
                  href="/inventory?priority=URGENT_ATTENTION"
                  className="text-xs font-semibold text-primary hover:underline"
                >
                  Filter in Inventory
                </Link>
              </CardHeader>
              <CardContent>
                {attentionItems.length === 0 ? (
                  <div className="rounded-control border border-border bg-background p-4 text-sm text-text-secondary">
                    <p className="font-medium text-text-primary">
                      No items currently flagged as Urgent Attention or Consume Soon.
                    </p>
                    {unknownItems.length > 0 ? (
                      <p className="mt-1 text-xs">
                        {unknownItems.length}{' '}
                        {unknownItems.length === 1 ? 'item has' : 'items have'} an{' '}
                        <strong>Unknown</strong> priority because date or storage information is
                        missing. Review them in Inventory to improve tracking.
                      </p>
                    ) : null}
                  </div>
                ) : (
                  <ul className="divide-y divide-border">
                    {attentionItems.map((item) => (
                      <li
                        key={item.id}
                        className="flex flex-col gap-3 py-4 first:pt-0 last:pb-0 sm:flex-row sm:items-center sm:justify-between"
                      >
                        <div className="min-w-0 flex-1 space-y-1">
                          <div className="flex flex-wrap items-center gap-2">
                            <Link
                              href={`/inventory/${item.id}`}
                              className="font-display text-sm font-bold text-text-primary hover:text-primary hover:underline"
                            >
                              {item.name}
                            </Link>
                            <StatusBadge status={item.priority} />
                            <span className="font-mono text-xs font-medium text-text-secondary tabular-nums">
                              {item.quantity} {item.unit}
                            </span>
                          </div>
                          <p className="text-xs text-text-secondary">
                            {item.latest_evaluation?.explanation ??
                              'Prioritized based on recorded dates and storage context.'}
                          </p>
                          <div className="flex flex-wrap gap-x-4 gap-y-1 text-[11px] text-text-secondary">
                            {item.storage_location_name ? (
                              <span>Location: {item.storage_location_name}</span>
                            ) : null}
                            {item.package_date ? (
                              <span>
                                Package date ({PACKAGE_DATE_TYPE_LABELS[item.package_date_type]}):{' '}
                                <span className="font-mono">
                                  {formatDateOnly(item.package_date)}
                                </span>
                              </span>
                            ) : null}
                            {item.estimated_shelf_life_end ? (
                              <span>
                                Estimated shelf-life end:{' '}
                                <span className="font-mono">
                                  {formatDateOnly(item.estimated_shelf_life_end)}
                                </span>
                              </span>
                            ) : null}
                          </div>
                        </div>

                        <div className="flex shrink-0 flex-wrap gap-2">
                          <Button
                            size="sm"
                            variant="secondary"
                            onClick={() => setConsumeTarget(toActionTarget(item))}
                          >
                            Consume
                          </Button>
                          <Button
                            size="sm"
                            variant="ghost"
                            onClick={() => setWasteTarget(toActionTarget(item))}
                          >
                            Discard
                          </Button>
                        </div>
                      </li>
                    ))}
                  </ul>
                )}
              </CardContent>
            </Card>

            {/* Planner Preview */}
            <Card>
              <CardHeader className="flex items-center justify-between gap-2">
                <div>
                  <CardTitle className="flex items-center gap-2">
                    <CalendarCheck2 className="h-4 w-4 text-primary" aria-hidden="true" />
                    <span>Planner Preview</span>
                  </CardTitle>
                  <CardDescription>Suggested items to use next</CardDescription>
                </div>
                <Link href="/planner" className="text-xs font-semibold text-primary hover:underline">
                  Open Planner
                </Link>
              </CardHeader>
              <CardContent>
                {plannerQuery.isLoading ? (
                  <LoadingSkeleton rows={2} label="Loading planner suggestions" />
                ) : plannerQuery.error ? (
                  <ErrorState
                    title="Planner unavailable"
                    message={getErrorMessage(plannerQuery.error)}
                    onRetry={() => void plannerQuery.refetch()}
                  />
                ) : recommendations.length === 0 ? (
                  <p className="text-sm text-text-secondary">
                    No specific consumption recommendations right now.
                  </p>
                ) : (
                  <ul className="space-y-3">
                    {recommendations.map((rec) => (
                      <li
                        key={rec.inventory_item_id}
                        className="rounded-control border border-border bg-background p-3"
                      >
                        <div className="flex items-start justify-between gap-2">
                          <Link
                            href={`/inventory/${rec.inventory_item_id}`}
                            className="text-sm font-semibold text-text-primary hover:text-primary hover:underline"
                          >
                            {rec.item_name}
                          </Link>
                          <StatusBadge status={rec.priority} />
                        </div>
                        <p className="mt-1 text-xs text-text-secondary">{rec.recommended_action}</p>
                        <p className="mt-1 text-[11px] text-text-secondary">{rec.reason}</p>
                        <div className="mt-2 flex items-center justify-between">
                          <span className="font-mono text-xs font-medium text-text-primary tabular-nums">
                            {rec.available_quantity} {rec.unit}
                          </span>
                          <Button
                            size="sm"
                            variant="secondary"
                            onClick={() =>
                              setConsumeTarget({
                                id: rec.inventory_item_id,
                                name: rec.item_name,
                                quantity: rec.available_quantity,
                                unit: rec.unit,
                              })
                            }
                          >
                            <Utensils className="h-3 w-3" aria-hidden="true" />
                            <span>Log used</span>
                          </Button>
                        </div>
                      </li>
                    ))}
                  </ul>
                )}
              </CardContent>
            </Card>
          </div>

          {/* Recently Added */}
          <Card>
            <CardHeader className="flex flex-wrap items-center justify-between gap-2">
              <div>
                <CardTitle>Recently Added</CardTitle>
                <CardDescription>Latest food batches recorded in {activeHousehold.name}.</CardDescription>
              </div>
              <Link
                href="/inventory"
                className="inline-flex items-center gap-1 text-xs font-semibold text-primary hover:underline"
              >
                <span>View all inventory</span>
                <ArrowRight className="h-3.5 w-3.5" aria-hidden="true" />
              </Link>
            </CardHeader>
            <CardContent>
              {recentQuery.error ? (
                <ErrorState
                  title="Unable to load recent items"
                  message={getErrorMessage(recentQuery.error)}
                  onRetry={() => void recentQuery.refetch()}
                />
              ) : recentItems.length === 0 ? (
                <p className="text-sm text-text-secondary">No recently added active items.</p>
              ) : (
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-3">
                  {recentItems.map((item) => (
                    <Link
                      key={item.id}
                      href={`/inventory/${item.id}`}
                      className="rounded-control border border-border bg-background p-4 transition-colors hover:border-primary"
                    >
                      <div className="flex items-start justify-between gap-2">
                        <p className="truncate font-display text-sm font-bold text-text-primary">
                          {item.name}
                        </p>
                        <StatusBadge status={item.priority} />
                      </div>
                      <p className="mt-1 font-mono text-xs text-text-secondary tabular-nums">
                        {item.quantity} {item.unit}
                        {item.storage_location_name ? ` · ${item.storage_location_name}` : ''}
                      </p>
                      <p className="mt-2 text-[11px] text-text-secondary">
                        Added {formatDateOnly(item.created_at)}
                      </p>
                    </Link>
                  ))}
                </div>
              )}
            </CardContent>
          </Card>

          <FoodSafetyDisclaimer />
        </>
      )}

      <ConsumeModal
        item={consumeTarget}
        isOpen={Boolean(consumeTarget)}
        onClose={() => setConsumeTarget(null)}
      />
      <WasteModal
        item={wasteTarget}
        isOpen={Boolean(wasteTarget)}
        onClose={() => setWasteTarget(null)}
      />
    </div>
  );
}
