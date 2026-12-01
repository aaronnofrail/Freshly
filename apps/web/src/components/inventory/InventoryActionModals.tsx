'use client';

import React, { useEffect } from 'react';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import type { InventoryItem, WasteReason } from '@/lib/api/types';
import {
  useAdjustStock,
  useRecordConsumption,
  useRecordWaste,
} from '@/lib/api/hooks';
import { ApiError, getErrorMessage } from '@/lib/api/errors';
import { useToast } from '@/lib/providers/AppProviders';
import {
  WASTE_REASONS,
  adjustmentSchema,
  createConsumptionSchema,
  createWasteSchema,
} from '@/lib/validation/schemas';
import { WASTE_REASON_LABELS } from '@/lib/utils/format';
import { Modal } from '@/components/ui/Modal';
import { FormField, Input, Select, Textarea } from '@/components/ui/Field';
import { Button } from '@/components/ui/Button';

export interface ItemActionTarget {
  id: string;
  name: string;
  quantity: number;
  unit: string;
  version?: number;
}

export function toActionTarget(item: InventoryItem): ItemActionTarget {
  return {
    id: item.id,
    name: item.name,
    quantity: item.quantity,
    unit: item.unit,
    version: item.version,
  };
}

// ============================================================================
// Consume Modal
// ============================================================================
interface ConsumeValues {
  quantity: number;
  notes?: string;
}

export function ConsumeModal({
  item,
  isOpen,
  onClose,
  onSuccess,
}: {
  item: ItemActionTarget | null;
  isOpen: boolean;
  onClose: () => void;
  onSuccess?: () => void;
}) {
  const { pushToast } = useToast();
  const recordConsumption = useRecordConsumption();

  const schema = React.useMemo(
    () => createConsumptionSchema(item?.quantity),
    [item?.quantity],
  );

  const {
    register,
    handleSubmit,
    setValue,
    reset,
    formState: { errors },
  } = useForm<ConsumeValues>({
    resolver: zodResolver(schema),
    defaultValues: {
      quantity: item ? Math.min(1, item.quantity) : 1,
      notes: '',
    },
  });

  useEffect(() => {
    if (isOpen && item) {
      reset({
        quantity: item.quantity > 0 ? Math.min(1, item.quantity) : 0,
        notes: '',
      });
    }
  }, [isOpen, item, reset]);

  if (!item) return null;

  const onSubmit = async (values: ConsumeValues) => {
    try {
      await recordConsumption.mutateAsync({
        itemId: item.id,
        payload: {
          quantity: values.quantity,
          unit: item.unit,
          notes: values.notes?.trim() ? values.notes.trim() : null,
          expected_version: item.version ?? null,
        },
      });
      pushToast({
        title: 'Consumption recorded',
        description: `Recorded ${values.quantity} ${item.unit} of ${item.name} consumed.`,
        variant: 'success',
      });
      onSuccess?.();
      onClose();
    } catch (err) {
      const message =
        err instanceof ApiError && err.status === 409
          ? 'This item was updated elsewhere. Refresh and try again.'
          : getErrorMessage(err);
      pushToast({
        title: 'Could not record consumption',
        description: message,
        variant: 'error',
      });
    }
  };

  return (
    <Modal
      isOpen={isOpen}
      onClose={onClose}
      title={`Record Consumption — ${item.name}`}
      description={`Available stock: ${item.quantity} ${item.unit}. Recording consumption appends an immutable ledger entry.`}
    >
      <form onSubmit={handleSubmit(onSubmit)} className="space-y-4" noValidate>
        <div className="flex flex-wrap gap-2">
          <Button
            type="button"
            variant="secondary"
            size="sm"
            onClick={() => setValue('quantity', item.quantity, { shouldValidate: true })}
          >
            Use all ({item.quantity} {item.unit})
          </Button>
          {item.quantity >= 2 ? (
            <Button
              type="button"
              variant="secondary"
              size="sm"
              onClick={() =>
                setValue('quantity', Number((item.quantity / 2).toFixed(2)), {
                  shouldValidate: true,
                })
              }
            >
              Use half ({Number((item.quantity / 2).toFixed(2))} {item.unit})
            </Button>
          ) : null}
        </div>

        <FormField
          id="consume-quantity"
          label={`Quantity consumed (${item.unit})`}
          required
          error={errors.quantity?.message}
        >
          <Input
            id="consume-quantity"
            type="number"
            step="any"
            min="0"
            max={item.quantity}
            hasError={Boolean(errors.quantity)}
            {...register('quantity')}
          />
        </FormField>

        <FormField id="consume-notes" label="Notes" error={errors.notes?.message}>
          <Textarea
            id="consume-notes"
            placeholder="Optional context, e.g., used for dinner"
            hasError={Boolean(errors.notes)}
            {...register('notes')}
          />
        </FormField>

        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={onClose}>
            Cancel
          </Button>
          <Button
            type="submit"
            isLoading={recordConsumption.isPending}
            loadingLabel="Recording..."
          >
            Confirm Consumption
          </Button>
        </div>
      </form>
    </Modal>
  );
}

// ============================================================================
// Waste Modal
// ============================================================================
interface WasteValues {
  quantity: number;
  reason: WasteReason;
  notes?: string;
}

export function WasteModal({
  item,
  isOpen,
  onClose,
  onSuccess,
}: {
  item: ItemActionTarget | null;
  isOpen: boolean;
  onClose: () => void;
  onSuccess?: () => void;
}) {
  const { pushToast } = useToast();
  const recordWaste = useRecordWaste();

  const schema = React.useMemo(
    () => createWasteSchema(item?.quantity),
    [item?.quantity],
  );

  const {
    register,
    handleSubmit,
    setValue,
    reset,
    formState: { errors },
  } = useForm<WasteValues>({
    resolver: zodResolver(schema),
    defaultValues: {
      quantity: item ? item.quantity : 1,
      reason: 'EXPIRED',
      notes: '',
    },
  });

  useEffect(() => {
    if (isOpen && item) {
      reset({
        quantity: item.quantity,
        reason: 'EXPIRED',
        notes: '',
      });
    }
  }, [isOpen, item, reset]);

  if (!item) return null;

  const onSubmit = async (values: WasteValues) => {
    try {
      await recordWaste.mutateAsync({
        itemId: item.id,
        payload: {
          quantity: values.quantity,
          unit: item.unit,
          reason: values.reason,
          notes: values.notes?.trim() ? values.notes.trim() : null,
          expected_version: item.version ?? null,
        },
      });
      pushToast({
        title: 'Waste recorded',
        description: `Recorded ${values.quantity} ${item.unit} of ${item.name} discarded.`,
        variant: 'info',
      });
      onSuccess?.();
      onClose();
    } catch (err) {
      const message =
        err instanceof ApiError && err.status === 409
          ? 'This item was updated elsewhere. Refresh and try again.'
          : getErrorMessage(err);
      pushToast({
        title: 'Could not record waste',
        description: message,
        variant: 'error',
      });
    }
  };

  return (
    <Modal
      isOpen={isOpen}
      onClose={onClose}
      title={`Record Food Waste — ${item.name}`}
      description={`Available stock: ${item.quantity} ${item.unit}. Waste records help household analytics track patterns accurately.`}
    >
      <form onSubmit={handleSubmit(onSubmit)} className="space-y-4" noValidate>
        <div className="flex flex-wrap gap-2">
          <Button
            type="button"
            variant="secondary"
            size="sm"
            onClick={() => setValue('quantity', item.quantity, { shouldValidate: true })}
          >
            Discard all ({item.quantity} {item.unit})
          </Button>
        </div>

        <FormField
          id="waste-quantity"
          label={`Quantity wasted (${item.unit})`}
          required
          error={errors.quantity?.message}
        >
          <Input
            id="waste-quantity"
            type="number"
            step="any"
            min="0"
            max={item.quantity}
            hasError={Boolean(errors.quantity)}
            {...register('quantity')}
          />
        </FormField>

        <FormField id="waste-reason" label="Reason" required error={errors.reason?.message}>
          <Select
            id="waste-reason"
            hasError={Boolean(errors.reason)}
            {...register('reason')}
          >
            {WASTE_REASONS.map((reason) => (
              <option key={reason} value={reason}>
                {WASTE_REASON_LABELS[reason]}
              </option>
            ))}
          </Select>
        </FormField>

        <FormField id="waste-notes" label="Notes" error={errors.notes?.message}>
          <Textarea
            id="waste-notes"
            placeholder="Optional detail on why the item was discarded"
            hasError={Boolean(errors.notes)}
            {...register('notes')}
          />
        </FormField>

        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={onClose}>
            Cancel
          </Button>
          <Button
            type="submit"
            variant="destructive"
            isLoading={recordWaste.isPending}
            loadingLabel="Recording..."
          >
            Confirm Discard
          </Button>
        </div>
      </form>
    </Modal>
  );
}

// ============================================================================
// Adjust / Restock Stock Modal
// ============================================================================
interface AdjustValues {
  transaction_type: 'ADJUSTED' | 'RESTOCKED';
  quantity_delta: number;
  reason?: string;
  notes?: string;
}

export function AdjustStockModal({
  item,
  isOpen,
  onClose,
  onSuccess,
}: {
  item: InventoryItem | null;
  isOpen: boolean;
  onClose: () => void;
  onSuccess?: () => void;
}) {
  const { pushToast } = useToast();
  const adjustStock = useAdjustStock();

  const {
    register,
    handleSubmit,
    watch,
    reset,
    formState: { errors },
  } = useForm<AdjustValues>({
    resolver: zodResolver(adjustmentSchema),
    defaultValues: {
      transaction_type: 'RESTOCKED',
      quantity_delta: 1,
      reason: '',
      notes: '',
    },
  });

  useEffect(() => {
    if (isOpen) {
      reset({
        transaction_type: 'RESTOCKED',
        quantity_delta: 1,
        reason: '',
        notes: '',
      });
    }
  }, [isOpen, reset]);

  if (!item) return null;

  const txType = watch('transaction_type');

  const onSubmit = async (values: AdjustValues) => {
    try {
      await adjustStock.mutateAsync({
        itemId: item.id,
        payload: {
          transaction_type: values.transaction_type,
          quantity_delta: values.quantity_delta,
          unit: item.unit,
          reason: values.reason?.trim() ? values.reason.trim() : null,
          notes: values.notes?.trim() ? values.notes.trim() : null,
          expected_version: item.version,
        },
      });
      pushToast({
        title: 'Stock updated',
        description: `Applied ${values.quantity_delta > 0 ? '+' : ''}${values.quantity_delta} ${item.unit} to ${item.name}.`,
        variant: 'success',
      });
      onSuccess?.();
      onClose();
    } catch (err) {
      const message =
        err instanceof ApiError && err.status === 409
          ? 'Version conflict: this item was modified by another action. Refresh and retry.'
          : getErrorMessage(err);
      pushToast({
        title: 'Could not adjust stock',
        description: message,
        variant: 'error',
      });
    }
  };

  return (
    <Modal
      isOpen={isOpen}
      onClose={onClose}
      title={`Adjust or Restock — ${item.name}`}
      description={`Current stock: ${item.quantity} ${item.unit} (version ${item.version}).`}
    >
      <form onSubmit={handleSubmit(onSubmit)} className="space-y-4" noValidate>
        <FormField
          id="adjust-type"
          label="Adjustment Type"
          required
          error={errors.transaction_type?.message}
        >
          <Select
            id="adjust-type"
            hasError={Boolean(errors.transaction_type)}
            {...register('transaction_type')}
          >
            <option value="RESTOCKED">Restock (add positive amount)</option>
            <option value="ADJUSTED">Inventory Correction (positive or negative delta)</option>
          </Select>
        </FormField>

        <FormField
          id="adjust-delta"
          label={`Quantity change (${item.unit})`}
          required
          hint={
            txType === 'RESTOCKED'
              ? 'Enter a positive quantity to add.'
              : 'Use a positive number to add or negative number (e.g., -1) to subtract.'
          }
          error={errors.quantity_delta?.message}
        >
          <Input
            id="adjust-delta"
            type="number"
            step="any"
            hasError={Boolean(errors.quantity_delta)}
            {...register('quantity_delta')}
          />
        </FormField>

        <FormField id="adjust-reason" label="Reason" error={errors.reason?.message}>
          <Input
            id="adjust-reason"
            placeholder="e.g., Grocery refill or recount correction"
            hasError={Boolean(errors.reason)}
            {...register('reason')}
          />
        </FormField>

        <FormField id="adjust-notes" label="Notes" error={errors.notes?.message}>
          <Textarea
            id="adjust-notes"
            placeholder="Optional notes"
            hasError={Boolean(errors.notes)}
            {...register('notes')}
          />
        </FormField>

        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={onClose}>
            Cancel
          </Button>
          <Button type="submit" isLoading={adjustStock.isPending} loadingLabel="Saving...">
            Apply Stock Change
          </Button>
        </div>
      </form>
    </Modal>
  );
}
