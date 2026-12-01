'use client';

import React, { useState } from 'react';
import Link from 'next/link';
import { useParams, useRouter } from 'next/navigation';
import { Archive, ArrowLeft, Edit3, History, RotateCcw } from 'lucide-react';
import type { UpdateInventoryItemRequest } from '@/lib/api/types';
import {
  useArchiveInventoryItem,
  useEvaluateExpiry,
  useExpiryHistory,
  useInventoryItem,
  useInventoryTransactions,
  useRestoreInventoryItem,
  useUpdateInventoryItem,
} from '@/lib/api/hooks';
import { ApiError, getErrorMessage } from '@/lib/api/errors';
import { useToast } from '@/lib/providers/AppProviders';
import {
  STORAGE_CONDITION_LABELS,
  TRANSACTION_TYPE_LABELS,
  WASTE_REASON_LABELS,
  formatDateOnly,
  formatDateTime,
} from '@/lib/utils/format';
import { ExpiryStatusCard } from '@/components/inventory/ExpiryStatusCard';
import {
  AdjustStockModal,
  ConsumeModal,
  WasteModal,
  toActionTarget,
} from '@/components/inventory/InventoryActionModals';
import { InventoryForm } from '@/components/inventory/InventoryForm';
import { Button } from '@/components/ui/Button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';
import { Modal } from '@/components/ui/Modal';
import { ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';
import { StatusBadge } from '@/components/ui/StatusBadge';

export default function InventoryDetailPage() {
  const params = useParams<{ id: string }>();
  const router = useRouter();
  const itemId = params.id ?? '';
  const { pushToast } = useToast();

  const [txPage, setTxPage] = useState(1);
  const [isEditing, setIsEditing] = useState(false);
  const [consumeOpen, setConsumeOpen] = useState(false);
  const [wasteOpen, setWasteOpen] = useState(false);
  const [adjustOpen, setAdjustOpen] = useState(false);
  const [archiveConfirmOpen, setArchiveConfirmOpen] = useState(false);

  const itemQuery = useInventoryItem(itemId);
  const txQuery = useInventoryTransactions(itemId, txPage);
  const evalHistoryQuery = useExpiryHistory(itemId);

  const updateItem = useUpdateInventoryItem(itemId);
  const evaluateExpiry = useEvaluateExpiry(itemId);
  const archiveItem = useArchiveInventoryItem();
  const restoreItem = useRestoreInventoryItem();

  if (itemQuery.isLoading) {
    return <LoadingSkeleton rows={5} label="Loading inventory item details" />;
  }

  if (itemQuery.error) {
    const isForbidden = itemQuery.error instanceof ApiError && itemQuery.error.status === 403;
    const isNotFound = itemQuery.error instanceof ApiError && itemQuery.error.status === 404;
    return (
      <div className="space-y-4">
        <Link
          href="/inventory"
          className="inline-flex items-center gap-1.5 text-xs font-medium text-text-secondary hover:text-primary"
        >
          <ArrowLeft className="h-3.5 w-3.5" aria-hidden="true" />
          <span>Back to Inventory</span>
        </Link>
        <ErrorState
          title={
            isForbidden
              ? 'Access restricted'
              : isNotFound
                ? 'Inventory item not found'
                : 'Unable to load inventory item'
          }
          message={getErrorMessage(itemQuery.error)}
          isForbidden={isForbidden}
          onRetry={isNotFound ? undefined : () => void itemQuery.refetch()}
        />
      </div>
    );
  }

  const item = itemQuery.data?.data;
  if (!item) {
    return (
      <ErrorState
        title="Inventory item unavailable"
        message="This inventory item could not be loaded."
      />
    );
  }

  const transactions = txQuery.data?.data ?? [];
  const txPagination = txQuery.data?.meta?.pagination;
  const evalHistory = evalHistoryQuery.data?.data ?? [];

  const handleSaveEdit = async (payload: UpdateInventoryItemRequest) => {
    try {
      await updateItem.mutateAsync(payload);
      setIsEditing(false);
      pushToast({
        title: 'Item updated',
        description: `Saved changes to "${item.name}".`,
        variant: 'success',
      });
    } catch (err) {
      const msg =
        err instanceof ApiError && err.status === 409
          ? 'Version conflict: someone else updated this item. Refresh and retry.'
          : getErrorMessage(err);
      pushToast({
        title: 'Failed to update item',
        description: msg,
        variant: 'error',
      });
    }
  };

  const handleReevaluate = async () => {
    try {
      await evaluateExpiry.mutateAsync({ force: true });
      pushToast({
        title: 'Expiry re-evaluated',
        description: 'Latest shelf-life and priority rules applied.',
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Re-evaluation failed',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleArchive = async () => {
    try {
      await archiveItem.mutateAsync(item.id);
      setArchiveConfirmOpen(false);
      pushToast({
        title: 'Item archived',
        description: `"${item.name}" was moved to archived inventory.`,
        variant: 'info',
      });
      router.push('/inventory');
    } catch (err) {
      pushToast({
        title: 'Unable to archive item',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleRestore = async () => {
    try {
      await restoreItem.mutateAsync(item.id);
      pushToast({
        title: 'Item restored',
        description: `"${item.name}" is active again.`,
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

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div>
          <Link
            href="/inventory"
            className="inline-flex items-center gap-1.5 text-xs font-medium text-text-secondary hover:text-primary"
          >
            <ArrowLeft className="h-3.5 w-3.5" aria-hidden="true" />
            <span>Back to Inventory</span>
          </Link>
          <div className="mt-2 flex flex-wrap items-center gap-3">
            <h1 className="font-display text-2xl font-bold tracking-tight text-text-primary sm:text-3xl">
              {item.name}
            </h1>
            <StatusBadge status={item.priority} showHint />
            <span className="rounded-control-sm border border-border bg-background px-2 py-0.5 font-mono text-xs font-semibold text-text-secondary">
              {item.status}
            </span>
          </div>
          <p className="mt-1 text-sm text-text-secondary">
            {item.category_name ? `${item.category_name} · ` : ''}
            Current stock:{' '}
            <strong className="font-mono text-text-primary tabular-nums">
              {item.quantity} {item.unit}
            </strong>{' '}
            · Version <span className="font-mono">v{item.version}</span>
          </p>
        </div>

        <div className="flex flex-wrap gap-2">
          {item.status === 'ACTIVE' && item.quantity > 0 ? (
            <>
              <Button variant="primary" onClick={() => setConsumeOpen(true)}>
                Record Consumption
              </Button>
              <Button variant="secondary" onClick={() => setWasteOpen(true)}>
                Record Discard
              </Button>
            </>
          ) : null}
          {item.status !== 'ARCHIVED' ? (
            <>
              <Button variant="secondary" onClick={() => setAdjustOpen(true)}>
                Adjust / Restock
              </Button>
              <Button variant="secondary" onClick={() => setIsEditing((prev) => !prev)}>
                <Edit3 className="h-4 w-4" aria-hidden="true" />
                <span>{isEditing ? 'Close Edit' : 'Edit'}</span>
              </Button>
              <Button variant="ghost" onClick={() => setArchiveConfirmOpen(true)}>
                <Archive className="h-4 w-4 text-error" aria-hidden="true" />
                <span className="text-error">Archive</span>
              </Button>
            </>
          ) : (
            <Button
              variant="secondary"
              isLoading={restoreItem.isPending}
              onClick={() => void handleRestore()}
            >
              <RotateCcw className="h-4 w-4" aria-hidden="true" />
              <span>Restore Item</span>
            </Button>
          )}
        </div>
      </div>

      {isEditing ? (
        <Card>
          <CardHeader>
            <CardTitle>Edit Item Details</CardTitle>
            <CardDescription>
              Use &ldquo;Adjust / Restock&rdquo; to change stock quantities via ledger transactions.
            </CardDescription>
          </CardHeader>
          <CardContent>
            <InventoryForm
              householdId={item.household_id}
              mode="edit"
              initialItem={item}
              isSubmitting={updateItem.isPending}
              onCancel={() => setIsEditing(false)}
              onSubmitEdit={handleSaveEdit}
            />
          </CardContent>
        </Card>
      ) : null}

      {/* Item Metadata Overview */}
      <Card>
        <CardHeader>
          <CardTitle>Item Information</CardTitle>
        </CardHeader>
        <CardContent>
          <dl className="grid grid-cols-1 gap-4 text-sm sm:grid-cols-2 lg:grid-cols-4">
            <div>
              <dt className="text-xs font-medium text-text-secondary">Storage Location</dt>
              <dd className="mt-1 font-semibold text-text-primary">
                {item.storage_location_name ?? 'Unspecified'}
              </dd>
            </div>
            <div>
              <dt className="text-xs font-medium text-text-secondary">Storage Condition</dt>
              <dd className="mt-1 font-semibold text-text-primary">
                {item.storage_condition
                  ? STORAGE_CONDITION_LABELS[item.storage_condition]
                  : 'Unknown'}
              </dd>
            </div>
            <div>
              <dt className="text-xs font-medium text-text-secondary">Purchase Date</dt>
              <dd className="mt-1 font-mono text-text-primary tabular-nums">
                {item.purchase_date ? formatDateOnly(item.purchase_date) : 'Not recorded'}
              </dd>
            </div>
            <div>
              <dt className="text-xs font-medium text-text-secondary">Opened Date</dt>
              <dd className="mt-1 font-mono text-text-primary tabular-nums">
                {item.opened_at ? formatDateOnly(item.opened_at) : 'Unopened / Not set'}
              </dd>
            </div>
          </dl>
          {item.notes ? (
            <div className="mt-4 rounded-control border border-border bg-background p-3 text-sm">
              <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">
                Notes
              </p>
              <p className="mt-1 whitespace-pre-wrap text-text-primary">{item.notes}</p>
            </div>
          ) : null}
        </CardContent>
      </Card>

      {/* Expiry Intelligence Card */}
      <ExpiryStatusCard
        item={item}
        onReevaluate={() => void handleReevaluate()}
        isEvaluating={evaluateExpiry.isPending}
      />

      {/* Transaction History */}
      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <History className="h-4 w-4 text-primary" aria-hidden="true" />
            <span>Transaction Ledger</span>
          </CardTitle>
          <CardDescription>
            Immutable record of initial stock, consumption, waste, and adjustments.
          </CardDescription>
        </CardHeader>
        <CardContent>
          {txQuery.isLoading ? (
            <LoadingSkeleton rows={3} label="Loading transaction history" />
          ) : txQuery.error ? (
            <ErrorState
              title="Unable to load transaction history"
              message={getErrorMessage(txQuery.error)}
              onRetry={() => void txQuery.refetch()}
            />
          ) : transactions.length === 0 ? (
            <p className="text-sm text-text-secondary">No transactions recorded yet.</p>
          ) : (
            <div className="space-y-4">
              <ul className="divide-y divide-border">
                {transactions.map((tx) => (
                  <li
                    key={tx.id}
                    className="flex flex-wrap items-center justify-between gap-3 py-3 first:pt-0 last:pb-0 text-sm"
                  >
                    <div className="space-y-0.5">
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="font-semibold text-text-primary">
                          {TRANSACTION_TYPE_LABELS[tx.transaction_type] ?? tx.transaction_type}
                        </span>
                        {tx.reason ? (
                          <span className="rounded bg-background px-2 py-0.5 text-xs text-text-secondary">
                            {WASTE_REASON_LABELS[tx.reason as keyof typeof WASTE_REASON_LABELS] ??
                              tx.reason}
                          </span>
                        ) : null}
                      </div>
                      {tx.notes ? (
                        <p className="text-xs text-text-secondary">{tx.notes}</p>
                      ) : null}
                      <p className="font-mono text-[11px] text-text-secondary">
                        {formatDateTime(tx.occurred_at ?? tx.created_at)}
                      </p>
                    </div>
                    <div className="text-right font-mono text-xs tabular-nums">
                      <p
                        className={`font-bold ${
                          tx.quantity_delta >= 0 ? 'text-success' : 'text-error'
                        }`}
                      >
                        {tx.quantity_delta >= 0 ? '+' : ''}
                        {tx.quantity_delta} {tx.unit}
                      </p>
                      <p className="text-text-secondary">
                        {tx.quantity_before} → {tx.quantity_after} {tx.unit}
                      </p>
                    </div>
                  </li>
                ))}
              </ul>

              {txPagination && txPagination.total_pages > 1 ? (
                <div className="flex items-center justify-between border-t border-border pt-3 text-xs">
                  <span className="text-text-secondary">
                    Page {txPagination.page} of {txPagination.total_pages}
                  </span>
                  <div className="flex gap-2">
                    <Button
                      size="sm"
                      variant="secondary"
                      disabled={!txPagination.has_prev}
                      onClick={() => setTxPage((p) => Math.max(1, p - 1))}
                    >
                      Previous
                    </Button>
                    <Button
                      size="sm"
                      variant="secondary"
                      disabled={!txPagination.has_next}
                      onClick={() => setTxPage((p) => p + 1)}
                    >
                      Next
                    </Button>
                  </div>
                </div>
              ) : null}
            </div>
          )}
        </CardContent>
      </Card>

      {/* Evaluation History */}
      {evalHistory.length > 0 ? (
        <Card>
          <CardHeader>
            <CardTitle>Evaluation Audit History</CardTitle>
            <CardDescription>Recent deterministic expiry evaluations for this batch.</CardDescription>
          </CardHeader>
          <CardContent>
            <ul className="divide-y divide-border text-xs">
              {evalHistory.map((ev) => (
                <li
                  key={ev.id}
                  className="flex flex-wrap items-center justify-between gap-2 py-2.5 first:pt-0 last:pb-0"
                >
                  <div>
                    <StatusBadge status={ev.priority} />
                    <span className="ml-2 text-text-primary">{ev.explanation}</span>
                  </div>
                  <span className="font-mono text-text-secondary">
                    {formatDateTime(ev.evaluated_at)}
                  </span>
                </li>
              ))}
            </ul>
          </CardContent>
        </Card>
      ) : null}

      <ConsumeModal
        item={toActionTarget(item)}
        isOpen={consumeOpen}
        onClose={() => setConsumeOpen(false)}
      />
      <WasteModal
        item={toActionTarget(item)}
        isOpen={wasteOpen}
        onClose={() => setWasteOpen(false)}
      />
      <AdjustStockModal
        item={item}
        isOpen={adjustOpen}
        onClose={() => setAdjustOpen(false)}
      />

      <Modal
        isOpen={archiveConfirmOpen}
        onClose={() => setArchiveConfirmOpen(false)}
        title={`Archive "${item.name}"?`}
        description="Archiving hides this item from active inventory while preserving its transaction history."
      >
        <div className="flex justify-end gap-2">
          <Button variant="secondary" onClick={() => setArchiveConfirmOpen(false)}>
            Cancel
          </Button>
          <Button
            variant="destructive"
            isLoading={archiveItem.isPending}
            loadingLabel="Archiving..."
            onClick={() => void handleArchive()}
          >
            Confirm Archive
          </Button>
        </div>
      </Modal>
    </div>
  );
}
