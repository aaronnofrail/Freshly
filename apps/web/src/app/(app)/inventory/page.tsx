'use client';

import React, { Suspense, useMemo, useState } from 'react';
import Link from 'next/link';
import { useSearchParams } from 'next/navigation';
import { Camera, Package, Plus, RotateCcw, Search } from 'lucide-react';
import type { ExpiryPriority, InventoryItem, InventoryStatus, ListInventoryParams } from '@/lib/api/types';
import {
  useFoodCategories,
  useInventoryList,
  useRestoreInventoryItem,
  useStorageLocations,
} from '@/lib/api/hooks';
import { ApiError, getErrorMessage } from '@/lib/api/errors';
import { useHousehold, useToast } from '@/lib/providers/AppProviders';
import { PACKAGE_DATE_TYPE_LABELS, formatDateOnly } from '@/lib/utils/format';
import { Button } from '@/components/ui/Button';
import { Card, CardContent } from '@/components/ui/Card';
import { Input, Select } from '@/components/ui/Field';
import { StatusBadge } from '@/components/ui/StatusBadge';
import {
  EmptyState,
  ErrorState,
  FoodSafetyDisclaimer,
  LoadingSkeleton,
} from '@/components/ui/StateFeedback';
import {
  AdjustStockModal,
  ConsumeModal,
  WasteModal,
  toActionTarget,
  type ItemActionTarget,
} from '@/components/inventory/InventoryActionModals';

function InventoryContent() {
  const searchParams = useSearchParams();
  const initialPriority = (searchParams.get('priority') as ExpiryPriority | null) ?? undefined;

  const { activeHousehold, activeHouseholdId } = useHousehold();
  const { pushToast } = useToast();

  const [search, setSearch] = useState('');
  const [status, setStatus] = useState<InventoryStatus>('ACTIVE');
  const [categoryId, setCategoryId] = useState('');
  const [storageLocationId, setStorageLocationId] = useState('');
  const [priority, setPriority] = useState<ExpiryPriority | ''>(initialPriority ?? '');
  const [sort, setSort] = useState<ListInventoryParams['sort']>('updated_at');
  const [order, setOrder] = useState<'asc' | 'desc'>('desc');
  const [page, setPage] = useState(1);

  const [consumeTarget, setConsumeTarget] = useState<ItemActionTarget | null>(null);
  const [wasteTarget, setWasteTarget] = useState<ItemActionTarget | null>(null);
  const [adjustTarget, setAdjustTarget] = useState<InventoryItem | null>(null);

  const queryParams = useMemo<ListInventoryParams>(
    () => ({
      page,
      limit: 20,
      search: search.trim() || undefined,
      status,
      category_id: categoryId || undefined,
      storage_location_id: storageLocationId || undefined,
      priority: priority || undefined,
      sort,
      order,
    }),
    [page, search, status, categoryId, storageLocationId, priority, sort, order],
  );

  const inventoryQuery = useInventoryList(activeHouseholdId, queryParams);
  const categoriesQuery = useFoodCategories();
  const locationsQuery = useStorageLocations(activeHouseholdId);
  const restoreItem = useRestoreInventoryItem();

  const items = inventoryQuery.data?.data ?? [];
  const pagination = inventoryQuery.data?.meta?.pagination;
  const categories = categoriesQuery.data?.data ?? [];
  const locations = locationsQuery.data?.data ?? [];

  const hasActiveFilters = Boolean(
    search.trim() || categoryId || storageLocationId || priority || status !== 'ACTIVE',
  );

  const resetFilters = () => {
    setSearch('');
    setStatus('ACTIVE');
    setCategoryId('');
    setStorageLocationId('');
    setPriority('');
    setSort('updated_at');
    setOrder('desc');
    setPage(1);
  };

  const handleRestore = async (item: InventoryItem) => {
    try {
      await restoreItem.mutateAsync(item.id);
      pushToast({
        title: 'Item restored',
        description: `"${item.name}" has been restored to active inventory.`,
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Unable to restore item',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  if (!activeHouseholdId || !activeHousehold) {
    return (
      <EmptyState
        title="No active household"
        description="Select or create a household before browsing inventory."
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
            Household Inventory
          </h1>
          <p className="mt-1 text-sm text-text-secondary">
            Browse, filter, and record consumption or waste for active pantry batches.
          </p>
        </div>

        <div className="flex flex-wrap gap-2.5">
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

      {/* Filters & Search */}
      <Card>
        <CardContent className="space-y-4 p-4">
          <div className="grid grid-cols-1 gap-3 md:grid-cols-12">
            <div className="relative md:col-span-4">
              <Search
                className="pointer-events-none absolute left-3 top-2.5 h-4 w-4 text-text-secondary"
                aria-hidden="true"
              />
              <Input
                aria-label="Search inventory items"
                value={search}
                onChange={(e) => {
                  setSearch(e.target.value);
                  setPage(1);
                }}
                placeholder="Search by food name..."
                className="pl-9"
              />
            </div>

            <div className="md:col-span-2">
              <Select
                aria-label="Filter by status"
                value={status}
                onChange={(e) => {
                  setStatus(e.target.value as InventoryStatus);
                  setPage(1);
                }}
              >
                <option value="ACTIVE">Active</option>
                <option value="DEPLETED">Depleted</option>
                <option value="ARCHIVED">Archived</option>
              </Select>
            </div>

            <div className="md:col-span-2">
              <Select
                aria-label="Filter by category"
                value={categoryId}
                onChange={(e) => {
                  setCategoryId(e.target.value);
                  setPage(1);
                }}
              >
                <option value="">All Categories</option>
                {categories.map((cat) => (
                  <option key={cat.id} value={cat.id}>
                    {cat.name}
                  </option>
                ))}
              </Select>
            </div>

            <div className="md:col-span-2">
              <Select
                aria-label="Filter by storage location"
                value={storageLocationId}
                onChange={(e) => {
                  setStorageLocationId(e.target.value);
                  setPage(1);
                }}
              >
                <option value="">All Locations</option>
                {locations.map((loc) => (
                  <option key={loc.id} value={loc.id}>
                    {loc.name}
                  </option>
                ))}
              </Select>
            </div>

            <div className="md:col-span-2">
              <Select
                aria-label="Filter by priority"
                value={priority}
                onChange={(e) => {
                  setPriority(e.target.value as ExpiryPriority | '');
                  setPage(1);
                }}
              >
                <option value="">All Priorities</option>
                <option value="URGENT_ATTENTION">Urgent Attention</option>
                <option value="CONSUME_SOON">Consume Soon</option>
                <option value="NORMAL">Normal</option>
                <option value="UNKNOWN">Unknown</option>
              </Select>
            </div>
          </div>

          <div className="flex flex-wrap items-center justify-between gap-3 border-t border-border pt-3">
            <div className="flex flex-wrap items-center gap-2 text-xs">
              <label htmlFor="inventory-sort" className="font-medium text-text-secondary">
                Sort by:
              </label>
              <Select
                id="inventory-sort"
                value={sort}
                onChange={(e) => setSort(e.target.value as ListInventoryParams['sort'])}
                className="w-auto py-1 text-xs"
              >
                <option value="updated_at">Last Updated</option>
                <option value="created_at">Recently Added</option>
                <option value="priority">Priority</option>
                <option value="package_date">Package Date</option>
                <option value="evaluated_date">Evaluated Date</option>
                <option value="name">Name</option>
                <option value="quantity">Quantity</option>
              </Select>
              <Select
                aria-label="Sort direction"
                value={order}
                onChange={(e) => setOrder(e.target.value as 'asc' | 'desc')}
                className="w-auto py-1 text-xs"
              >
                <option value="desc">Descending</option>
                <option value="asc">Ascending</option>
              </Select>
            </div>

            {hasActiveFilters ? (
              <Button variant="ghost" size="sm" onClick={resetFilters}>
                <RotateCcw className="h-3.5 w-3.5" aria-hidden="true" />
                <span>Clear filters</span>
              </Button>
            ) : null}
          </div>
        </CardContent>
      </Card>

      {/* Inventory Results */}
      {inventoryQuery.isLoading ? (
        <LoadingSkeleton rows={5} label="Loading household inventory" />
      ) : inventoryQuery.error ? (
        <ErrorState
          title="Unable to load inventory"
          message={getErrorMessage(inventoryQuery.error)}
          isForbidden={
            inventoryQuery.error instanceof ApiError && inventoryQuery.error.status === 403
          }
          onRetry={() => void inventoryQuery.refetch()}
        />
      ) : items.length === 0 ? (
        <EmptyState
          icon={<Package className="h-10 w-10 text-primary" aria-hidden="true" />}
          title={hasActiveFilters ? 'No matching food items' : 'No inventory items yet'}
          description={
            hasActiveFilters
              ? 'Try clearing your search or filter selections to see more items.'
              : 'Add food manually or scan a package label to start tracking this household pantry.'
          }
          action={
            hasActiveFilters ? (
              <Button variant="secondary" onClick={resetFilters}>
                Clear filters
              </Button>
            ) : (
              <>
                <Link
                  href="/inventory/new"
                  className="inline-flex h-10 items-center gap-2 rounded-control bg-primary px-4 text-sm font-semibold text-white hover:bg-[#123d30]"
                >
                  <Plus className="h-4 w-4" aria-hidden="true" />
                  <span>Add Item</span>
                </Link>
                <Link
                  href="/scans"
                  className="inline-flex h-10 items-center gap-2 rounded-control border border-border bg-surface px-4 text-sm font-medium text-text-primary hover:bg-background"
                >
                  <Camera className="h-4 w-4 text-primary" aria-hidden="true" />
                  <span>Scan Food</span>
                </Link>
              </>
            )
          }
        />
      ) : (
        <>
          {/* Desktop Table */}
          <div className="hidden overflow-x-auto rounded-card border border-border bg-surface shadow-card md:block">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-border bg-background/70 text-xs font-semibold uppercase tracking-wider text-text-secondary">
                <tr>
                  <th className="px-4 py-3">Food Item</th>
                  <th className="px-4 py-3">Quantity</th>
                  <th className="px-4 py-3">Storage</th>
                  <th className="px-4 py-3">Package Date vs Shelf-Life</th>
                  <th className="px-4 py-3">Priority</th>
                  <th className="px-4 py-3 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border">
                {items.map((item) => (
                  <tr key={item.id} className="hover:bg-background/40">
                    <td className="px-4 py-3.5">
                      <Link
                        href={`/inventory/${item.id}`}
                        className="font-display font-bold text-text-primary hover:text-primary hover:underline"
                      >
                        {item.name}
                      </Link>
                      {item.category_name ? (
                        <p className="text-xs text-text-secondary">{item.category_name}</p>
                      ) : null}
                    </td>
                    <td className="px-4 py-3.5 font-mono font-semibold text-text-primary tabular-nums">
                      {item.quantity} {item.unit}
                    </td>
                    <td className="px-4 py-3.5 text-xs text-text-secondary">
                      {item.storage_location_name ?? 'Unspecified'}
                    </td>
                    <td className="px-4 py-3.5 text-xs">
                      <p className="text-text-primary">
                        Pkg:{' '}
                        <span className="font-mono tabular-nums">
                          {item.package_date ? formatDateOnly(item.package_date) : 'Not set'}
                        </span>
                        {item.package_date ? (
                          <span className="ml-1 text-text-secondary">
                            ({PACKAGE_DATE_TYPE_LABELS[item.package_date_type]})
                          </span>
                        ) : null}
                      </p>
                      <p className="mt-0.5 text-text-secondary">
                        Est. shelf-life:{' '}
                        <span className="font-mono tabular-nums">
                          {item.estimated_shelf_life_end
                            ? formatDateOnly(item.estimated_shelf_life_end)
                            : 'N/A'}
                        </span>
                      </p>
                    </td>
                    <td className="px-4 py-3.5">
                      <StatusBadge status={item.priority} />
                    </td>
                    <td className="px-4 py-3.5 text-right">
                      <div className="inline-flex items-center justify-end gap-1.5">
                        {item.status === 'ACTIVE' && item.quantity > 0 ? (
                          <>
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
                          </>
                        ) : null}
                        {item.status !== 'ARCHIVED' ? (
                          <Button
                            size="sm"
                            variant="ghost"
                            onClick={() => setAdjustTarget(item)}
                          >
                            Adjust
                          </Button>
                        ) : (
                          <Button
                            size="sm"
                            variant="secondary"
                            isLoading={restoreItem.isPending}
                            onClick={() => void handleRestore(item)}
                          >
                            Restore
                          </Button>
                        )}
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          {/* Mobile Cards */}
          <div className="space-y-3 md:hidden">
            {items.map((item) => (
              <Card key={item.id}>
                <CardContent className="space-y-3 p-4">
                  <div className="flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <Link
                        href={`/inventory/${item.id}`}
                        className="font-display text-base font-bold text-text-primary hover:text-primary hover:underline"
                      >
                        {item.name}
                      </Link>
                      <p className="mt-0.5 font-mono text-xs font-semibold text-text-secondary tabular-nums">
                        {item.quantity} {item.unit}
                        {item.storage_location_name ? ` · ${item.storage_location_name}` : ''}
                      </p>
                    </div>
                    <StatusBadge status={item.priority} />
                  </div>

                  <div className="grid grid-cols-2 gap-2 rounded-control border border-border bg-background p-2.5 text-xs">
                    <div>
                      <span className="block text-[11px] text-text-secondary">Package Date</span>
                      <span className="font-mono font-medium text-text-primary tabular-nums">
                        {item.package_date ? formatDateOnly(item.package_date) : 'Not set'}
                      </span>
                    </div>
                    <div>
                      <span className="block text-[11px] text-text-secondary">Est. Shelf-Life</span>
                      <span className="font-mono font-medium text-text-primary tabular-nums">
                        {item.estimated_shelf_life_end
                          ? formatDateOnly(item.estimated_shelf_life_end)
                          : 'N/A'}
                      </span>
                    </div>
                  </div>

                  <div className="flex flex-wrap gap-2">
                    <Link
                      href={`/inventory/${item.id}`}
                      className="inline-flex h-8 items-center rounded-control-sm border border-border bg-surface px-3 text-xs font-medium text-text-primary hover:bg-background"
                    >
                      Details
                    </Link>
                    {item.status === 'ACTIVE' && item.quantity > 0 ? (
                      <>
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
                      </>
                    ) : null}
                    {item.status === 'ARCHIVED' ? (
                      <Button
                        size="sm"
                        variant="secondary"
                        onClick={() => void handleRestore(item)}
                      >
                        Restore
                      </Button>
                    ) : null}
                  </div>
                </CardContent>
              </Card>
            ))}
          </div>

          {/* Pagination */}
          {pagination && pagination.total_pages > 1 ? (
            <div className="flex flex-wrap items-center justify-between gap-3 rounded-card border border-border bg-surface px-4 py-3 text-xs">
              <p className="text-text-secondary">
                Page <span className="font-mono font-semibold">{pagination.page}</span> of{' '}
                <span className="font-mono font-semibold">{pagination.total_pages}</span> (
                {pagination.total_items} items)
              </p>
              <div className="flex gap-2">
                <Button
                  size="sm"
                  variant="secondary"
                  disabled={!pagination.has_prev}
                  onClick={() => setPage((p) => Math.max(1, p - 1))}
                >
                  Previous
                </Button>
                <Button
                  size="sm"
                  variant="secondary"
                  disabled={!pagination.has_next}
                  onClick={() => setPage((p) => p + 1)}
                >
                  Next
                </Button>
              </div>
            </div>
          ) : null}
        </>
      )}

      <FoodSafetyDisclaimer compact />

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
      <AdjustStockModal
        item={adjustTarget}
        isOpen={Boolean(adjustTarget)}
        onClose={() => setAdjustTarget(null)}
      />
    </div>
  );
}

export default function InventoryPage() {
  return (
    <Suspense fallback={<LoadingSkeleton rows={4} label="Loading inventory page" />}>
      <InventoryContent />
    </Suspense>
  );
}
