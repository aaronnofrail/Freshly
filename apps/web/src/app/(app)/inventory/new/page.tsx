'use client';

import React, { useEffect, useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { ArrowLeft, Camera } from 'lucide-react';
import type { CreateInventoryItemRequest } from '@/lib/api/types';
import { useCreateInventoryItem } from '@/lib/api/hooks';
import { getErrorMessage } from '@/lib/api/errors';
import { useHousehold, useToast } from '@/lib/providers/AppProviders';
import { InventoryForm } from '@/components/inventory/InventoryForm';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';
import { EmptyState, FoodSafetyDisclaimer } from '@/components/ui/StateFeedback';
import { Modal } from '@/components/ui/Modal';
import { Button } from '@/components/ui/Button';

export default function AddInventoryPage() {
  const router = useRouter();
  const { activeHousehold, activeHouseholdId } = useHousehold();
  const { pushToast } = useToast();

  const createItem = useCreateInventoryItem(activeHouseholdId ?? '');
  const [isDirty, setIsDirty] = useState(false);
  const [confirmDiscardOpen, setConfirmDiscardOpen] = useState(false);

  useEffect(() => {
    if (!isDirty) return;
    const handleBeforeUnload = (e: BeforeUnloadEvent) => {
      e.preventDefault();
      e.returnValue = '';
    };
    window.addEventListener('beforeunload', handleBeforeUnload);
    return () => window.removeEventListener('beforeunload', handleBeforeUnload);
  }, [isDirty]);

  if (!activeHouseholdId || !activeHousehold) {
    return (
      <EmptyState
        title="No active household"
        description="Create or join a household before adding inventory items."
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

  const handleSubmitCreate = async (payload: CreateInventoryItemRequest) => {
    try {
      const res = await createItem.mutateAsync(payload);
      setIsDirty(false);
      pushToast({
        title: 'Food item saved',
        description: `Added "${res.data.name}" to ${activeHousehold.name}.`,
        variant: 'success',
      });
      router.push(`/inventory/${res.data.id}`);
    } catch (err) {
      pushToast({
        title: 'Failed to save food item',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleCancel = () => {
    if (isDirty) {
      setConfirmDiscardOpen(true);
    } else {
      router.push('/inventory');
    }
  };

  return (
    <div className="mx-auto max-w-3xl space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <Link
            href="/inventory"
            className="inline-flex items-center gap-1.5 text-xs font-medium text-text-secondary hover:text-primary"
          >
            <ArrowLeft className="h-3.5 w-3.5" aria-hidden="true" />
            <span>Back to Inventory</span>
          </Link>
          <h1 className="mt-1 font-display text-2xl font-bold tracking-tight text-text-primary">
            Add Food Item
          </h1>
          <p className="text-sm text-text-secondary">
            Adding to <strong className="text-text-primary">{activeHousehold.name}</strong>.
          </p>
        </div>

        <Link
          href="/scans"
          className="inline-flex h-10 items-center gap-2 rounded-control border border-border bg-surface px-4 text-sm font-medium text-text-primary hover:bg-background"
        >
          <Camera className="h-4 w-4 text-primary" aria-hidden="true" />
          <span>Switch to Scan Food</span>
        </Link>
      </div>

      <Card>
        <CardHeader>
          <CardTitle>Manual Entry</CardTitle>
          <CardDescription>
            Enter the food name, quantity, and unit. Optional dates and storage conditions help
            Expiry Intelligence provide clearer recommendations.
          </CardDescription>
        </CardHeader>
        <CardContent>
          <InventoryForm
            householdId={activeHouseholdId}
            mode="create"
            isSubmitting={createItem.isPending}
            onDirtyChange={setIsDirty}
            onCancel={handleCancel}
            onSubmitCreate={handleSubmitCreate}
          />
        </CardContent>
      </Card>

      <FoodSafetyDisclaimer compact />

      <Modal
        isOpen={confirmDiscardOpen}
        onClose={() => setConfirmDiscardOpen(false)}
        title="Discard unsaved changes?"
        description="You have entered details that have not been saved yet."
      >
        <div className="flex justify-end gap-2">
          <Button variant="secondary" onClick={() => setConfirmDiscardOpen(false)}>
            Continue Editing
          </Button>
          <Button
            variant="destructive"
            onClick={() => {
              setIsDirty(false);
              setConfirmDiscardOpen(false);
              router.push('/inventory');
            }}
          >
            Discard & Leave
          </Button>
        </div>
      </Modal>
    </div>
  );
}
