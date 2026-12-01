'use client';

import React, { useState } from 'react';
import Link from 'next/link';
import { CalendarCheck2, Info, Plus, Utensils } from 'lucide-react';
import {
  useFoodCategories,
  usePlannerRecommendations,
  useStorageLocations,
} from '@/lib/api/hooks';
import { getErrorMessage } from '@/lib/api/errors';
import { useHousehold } from '@/lib/providers/AppProviders';
import { DATE_BASIS_LABELS, formatDateOnly } from '@/lib/utils/format';
import { Button } from '@/components/ui/Button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';
import { Select } from '@/components/ui/Field';
import { StatusBadge } from '@/components/ui/StatusBadge';
import {
  EmptyState,
  ErrorState,
  FoodSafetyDisclaimer,
  LoadingSkeleton,
} from '@/components/ui/StateFeedback';
import {
  ConsumeModal,
  type ItemActionTarget,
} from '@/components/inventory/InventoryActionModals';

export default function PlannerPage() {
  const { activeHousehold, activeHouseholdId } = useHousehold();
  const [categoryId, setCategoryId] = useState('');
  const [storageLocationId, setStorageLocationId] = useState('');
  const [consumeTarget, setConsumeTarget] = useState<ItemActionTarget | null>(null);

  const categoriesQuery = useFoodCategories();
  const locationsQuery = useStorageLocations(activeHouseholdId);
  const plannerQuery = usePlannerRecommendations(activeHouseholdId, {
    limit: 30,
    category_id: categoryId || undefined,
    storage_location_id: storageLocationId || undefined,
  });

  const categories = categoriesQuery.data?.data ?? [];
  const locations = locationsQuery.data?.data ?? [];
  const recommendations = plannerQuery.data?.data?.recommendations ?? [];
  const disclaimer = plannerQuery.data?.data?.disclaimer;

  if (!activeHouseholdId || !activeHousehold) {
    return (
      <EmptyState
        title="No active household"
        description="Select or create a household to view consumption recommendations."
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

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div>
          <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">
            {activeHousehold.name}
          </p>
          <h1 className="mt-1 font-display text-2xl font-bold tracking-tight text-text-primary sm:text-3xl">
            Consumption Planner
          </h1>
          <p className="mt-1 text-sm text-text-secondary">
            Prioritized suggestions from your active household inventory. Inventory updates only
            when you explicitly confirm consumption.
          </p>
        </div>

        <Link
          href="/inventory"
          className="inline-flex h-10 items-center rounded-control border border-border bg-surface px-4 text-sm font-medium text-text-primary hover:bg-background"
        >
          Browse Full Inventory
        </Link>
      </div>

      {/* Filters */}
      <Card>
        <CardContent className="grid grid-cols-1 gap-3 p-4 sm:grid-cols-2">
          <div>
            <label
              htmlFor="planner-category-filter"
              className="mb-1 block text-xs font-medium text-text-secondary"
            >
              Filter by category
            </label>
            <Select
              id="planner-category-filter"
              value={categoryId}
              onChange={(e) => setCategoryId(e.target.value)}
            >
              <option value="">All Categories</option>
              {categories.map((cat) => (
                <option key={cat.id} value={cat.id}>
                  {cat.name}
                </option>
              ))}
            </Select>
          </div>

          <div>
            <label
              htmlFor="planner-location-filter"
              className="mb-1 block text-xs font-medium text-text-secondary"
            >
              Filter by storage location
            </label>
            <Select
              id="planner-location-filter"
              value={storageLocationId}
              onChange={(e) => setStorageLocationId(e.target.value)}
            >
              <option value="">All Storage Locations</option>
              {locations.map((loc) => (
                <option key={loc.id} value={loc.id}>
                  {loc.name}
                </option>
              ))}
            </Select>
          </div>
        </CardContent>
      </Card>

      {disclaimer ? (
        <div className="flex items-start gap-2.5 rounded-card border border-info/30 bg-[#EFF5F9] p-4 text-xs text-[#2B4960]">
          <Info className="mt-0.5 h-4 w-4 shrink-0 text-info" aria-hidden="true" />
          <p>{disclaimer}</p>
        </div>
      ) : null}

      {plannerQuery.isLoading ? (
        <LoadingSkeleton rows={4} label="Loading consumption planner recommendations" />
      ) : plannerQuery.error ? (
        <ErrorState
          title="Unable to load recommendations"
          message={getErrorMessage(plannerQuery.error)}
          onRetry={() => void plannerQuery.refetch()}
        />
      ) : recommendations.length === 0 ? (
        <EmptyState
          icon={<CalendarCheck2 className="h-10 w-10 text-primary" aria-hidden="true" />}
          title="No consumption recommendations available"
          description={
            categoryId || storageLocationId
              ? 'No active items match the selected category or storage filters.'
              : 'Add food items to your household inventory to see prioritized consumption guidance.'
          }
          action={
            categoryId || storageLocationId ? (
              <Button
                variant="secondary"
                onClick={() => {
                  setCategoryId('');
                  setStorageLocationId('');
                }}
              >
                Reset filters
              </Button>
            ) : (
              <Link
                href="/inventory/new"
                className="inline-flex h-10 items-center gap-2 rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
              >
                <Plus className="h-4 w-4" aria-hidden="true" />
                <span>Add Food Item</span>
              </Link>
            )
          }
        />
      ) : (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          {recommendations.map((rec) => (
            <Card key={rec.inventory_item_id}>
              <CardHeader className="flex flex-wrap items-start justify-between gap-2">
                <div>
                  <CardTitle>
                    <Link
                      href={`/inventory/${rec.inventory_item_id}`}
                      className="hover:text-primary hover:underline"
                    >
                      {rec.item_name}
                    </Link>
                  </CardTitle>
                  <CardDescription>
                    <span className="font-mono font-semibold text-text-primary tabular-nums">
                      {rec.available_quantity} {rec.unit}
                    </span>
                    {rec.category_name ? ` · ${rec.category_name}` : ''}
                    {rec.storage_location_name ? ` · ${rec.storage_location_name}` : ''}
                  </CardDescription>
                </div>
                <StatusBadge status={rec.priority} showHint />
              </CardHeader>
              <CardContent className="space-y-3">
                <div className="rounded-control border border-border bg-background p-3 text-xs">
                  <p className="font-semibold text-text-primary">{rec.recommended_action}</p>
                  <p className="mt-1 text-text-secondary">{rec.reason}</p>
                  {rec.evaluated_date || rec.date_basis ? (
                    <p className="mt-2 font-mono text-[11px] text-text-secondary">
                      {rec.date_basis
                        ? `${DATE_BASIS_LABELS[rec.date_basis] ?? rec.date_basis}: `
                        : ''}
                      {rec.evaluated_date ? formatDateOnly(rec.evaluated_date) : 'No date'}
                    </p>
                  ) : null}
                </div>

                <div className="flex flex-wrap items-center justify-between gap-2">
                  <Link
                    href={`/inventory/${rec.inventory_item_id}`}
                    className="text-xs font-semibold text-primary hover:underline"
                  >
                    Inspect item & dates
                  </Link>
                  <Button
                    size="sm"
                    onClick={() =>
                      setConsumeTarget({
                        id: rec.inventory_item_id,
                        name: rec.item_name,
                        quantity: rec.available_quantity,
                        unit: rec.unit,
                      })
                    }
                  >
                    <Utensils className="h-3.5 w-3.5" aria-hidden="true" />
                    <span>Record Consumption</span>
                  </Button>
                </div>
              </CardContent>
            </Card>
          ))}
        </div>
      )}

      <FoodSafetyDisclaimer />

      <ConsumeModal
        item={consumeTarget}
        isOpen={Boolean(consumeTarget)}
        onClose={() => setConsumeTarget(null)}
      />
    </div>
  );
}
