'use client';

import React, { useEffect, useMemo, useState } from 'react';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { Plus } from 'lucide-react';
import type {
  CreateInventoryItemRequest,
  FoodProduct,
  InventoryItem,
  PackageDateType,
  StorageCondition,
  StorageLocationType,
  UpdateInventoryItemRequest,
} from '@/lib/api/types';
import {
  useCreateStorageLocation,
  useFoodCategories,
  useFoodProducts,
  useMeasurementUnits,
  useStorageLocations,
} from '@/lib/api/hooks';
import { getErrorMessage } from '@/lib/api/errors';
import { useToast } from '@/lib/providers/AppProviders';
import {
  PACKAGE_DATE_TYPES,
  STORAGE_CONDITIONS,
  STORAGE_LOCATION_TYPES,
  editInventoryItemSchema,
  inventoryItemFormSchema,
} from '@/lib/validation/schemas';
import {
  PACKAGE_DATE_TYPE_LABELS,
  STORAGE_CONDITION_LABELS,
  STORAGE_LOCATION_TYPE_LABELS,
} from '@/lib/utils/format';
import { FormField, Input, Select, Textarea } from '@/components/ui/Field';
import { Button } from '@/components/ui/Button';
import { ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';

export interface InventoryFormValues {
  name: string;
  category_id: string;
  quantity: number;
  unit: string;
  storage_location_id?: string;
  storage_condition: StorageCondition;
  purchase_date?: string;
  package_date?: string;
  package_date_type: PackageDateType;
  opened_at?: string;
  notes?: string;
  food_product_id?: string;
}

export interface InventoryFormProps {
  householdId: string;
  mode: 'create' | 'edit';
  initialItem?: InventoryItem;
  isSubmitting?: boolean;
  submitLabel?: string;
  onCancel?: () => void;
  onDirtyChange?: (isDirty: boolean) => void;
  onSubmitCreate?: (payload: CreateInventoryItemRequest) => Promise<void>;
  onSubmitEdit?: (payload: UpdateInventoryItemRequest) => Promise<void>;
}

function toDateInputValue(isoOrDate?: string | null): string {
  if (!isoOrDate) return '';
  const match = /^(\d{4}-\d{2}-\d{2})/.exec(isoOrDate);
  return match?.[1] ?? '';
}

export function InventoryForm({
  householdId,
  mode,
  initialItem,
  isSubmitting = false,
  submitLabel,
  onCancel,
  onDirtyChange,
  onSubmitCreate,
  onSubmitEdit,
}: InventoryFormProps) {
  const { pushToast } = useToast();
  const categoriesQuery = useFoodCategories();
  const unitsQuery = useMeasurementUnits();
  const locationsQuery = useStorageLocations(householdId);
  const createLocation = useCreateStorageLocation(householdId);

  const [productSearch, setProductSearch] = useState('');
  const productsQuery = useFoodProducts(productSearch, productSearch.trim().length >= 2);
  const [showNewLocation, setShowNewLocation] = useState(false);
  const [newLocName, setNewLocName] = useState('');
  const [newLocType, setNewLocType] = useState<StorageLocationType>('REFRIGERATOR');

  const categories = useMemo(
    () => categoriesQuery.data?.data ?? [],
    [categoriesQuery.data],
  );
  const units = useMemo(() => unitsQuery.data?.data ?? [], [unitsQuery.data]);
  const locations = locationsQuery.data?.data ?? [];
  const products = productsQuery.data?.data ?? [];

  const schema = mode === 'edit' ? editInventoryItemSchema : inventoryItemFormSchema;

  const {
    register,
    handleSubmit,
    setValue,
    watch,
    formState: { errors, isDirty },
  } = useForm<InventoryFormValues>({
    resolver: zodResolver(schema),
    defaultValues: {
      name: initialItem?.name ?? '',
      category_id: initialItem?.category_id ?? '',
      quantity: initialItem?.quantity ?? 1,
      unit: initialItem?.unit ?? '',
      storage_location_id: initialItem?.storage_location_id ?? '',
      storage_condition: initialItem?.storage_condition ?? 'UNKNOWN',
      purchase_date: toDateInputValue(initialItem?.purchase_date),
      package_date: toDateInputValue(initialItem?.package_date),
      package_date_type: initialItem?.package_date_type ?? 'UNKNOWN',
      opened_at: toDateInputValue(initialItem?.opened_at),
      notes: initialItem?.notes ?? '',
      food_product_id: initialItem?.food_product_id ?? '',
    },
  });

  useEffect(() => {
    onDirtyChange?.(isDirty);
  }, [isDirty, onDirtyChange]);

  // Default unit / category when creating if none chosen yet
  const currentCategoryId = watch('category_id');
  const currentUnit = watch('unit');
  useEffect(() => {
    if (mode === 'create' && !currentCategoryId && categories[0]) {
      setValue('category_id', categories[0].id);
    }
  }, [mode, currentCategoryId, categories, setValue]);

  useEffect(() => {
    if (mode === 'create' && !currentUnit && units[0]) {
      setValue('unit', units[0].code);
    }
  }, [mode, currentUnit, units, setValue]);

  const handleSelectProduct = (product: FoodProduct) => {
    setValue('name', product.name, { shouldDirty: true, shouldValidate: true });
    setValue('category_id', product.category_id, { shouldDirty: true, shouldValidate: true });
    setValue('food_product_id', product.id, { shouldDirty: true });
    if (product.default_unit_code) {
      setValue('unit', product.default_unit_code, { shouldDirty: true, shouldValidate: true });
    }
    setProductSearch('');
  };

  const handleCreateStorageLocation = async () => {
    const trimmed = newLocName.trim();
    if (!trimmed) return;
    try {
      const created = await createLocation.mutateAsync({
        name: trimmed,
        storage_type: newLocType,
      });
      setValue('storage_location_id', created.data.id, { shouldDirty: true });
      setNewLocName('');
      setShowNewLocation(false);
      pushToast({
        title: 'Storage location added',
        description: `Selected "${created.data.name}".`,
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Unable to add storage location',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleFormSubmit = async (values: InventoryFormValues) => {
    const openedIso = values.opened_at?.trim()
      ? `${values.opened_at.trim()}T00:00:00Z`
      : null;

    if (mode === 'create' && onSubmitCreate) {
      await onSubmitCreate({
        name: values.name.trim(),
        category_id: values.category_id,
        quantity: Number(values.quantity),
        unit: values.unit,
        storage_location_id: values.storage_location_id || null,
        storage_condition: values.storage_condition,
        purchase_date: values.purchase_date?.trim() || null,
        package_date: values.package_date?.trim() || null,
        package_date_type: values.package_date_type,
        opened_at: openedIso,
        notes: values.notes?.trim() || null,
        food_product_id: values.food_product_id || null,
      });
    } else if (mode === 'edit' && onSubmitEdit) {
      await onSubmitEdit({
        expected_version: initialItem?.version,
        name: values.name.trim(),
        category_id: values.category_id,
        storage_location_id: values.storage_location_id || null,
        storage_condition: values.storage_condition,
        purchase_date: values.purchase_date?.trim() || null,
        package_date: values.package_date?.trim() || null,
        package_date_type: values.package_date_type,
        opened_at: openedIso,
        notes: values.notes?.trim() || null,
      });
    }
  };

  if (categoriesQuery.isLoading || unitsQuery.isLoading || locationsQuery.isLoading) {
    return <LoadingSkeleton rows={4} label="Loading inventory form options" />;
  }

  if (categoriesQuery.error || unitsQuery.error) {
    return (
      <ErrorState
        title="Unable to load food catalog"
        message={getErrorMessage(categoriesQuery.error ?? unitsQuery.error)}
        onRetry={() => {
          void categoriesQuery.refetch();
          void unitsQuery.refetch();
        }}
      />
    );
  }

  return (
    <form onSubmit={handleSubmit(handleFormSubmit)} className="space-y-6" noValidate>
      {mode === 'create' ? (
        <div className="rounded-control border border-border bg-background p-4">
          <FormField
            id="catalog-product-search"
            label="Quick Match from Food Catalog"
            hint="Optional: type at least 2 characters to pre-fill name, category, and default unit."
          >
            <Input
              id="catalog-product-search"
              value={productSearch}
              onChange={(e) => setProductSearch(e.target.value)}
              placeholder="Search catalog foods (e.g., Whole Milk, Spinach)..."
            />
          </FormField>
          {productSearch.trim().length >= 2 && products.length > 0 ? (
            <ul
              aria-label="Catalog suggestions"
              className="mt-2 max-h-40 divide-y divide-border overflow-y-auto rounded-control border border-border bg-surface"
            >
              {products.map((prod) => (
                <li key={prod.id}>
                  <button
                    type="button"
                    onClick={() => handleSelectProduct(prod)}
                    className="flex w-full items-center justify-between px-3 py-2 text-left text-sm hover:bg-background"
                  >
                    <span className="font-medium text-text-primary">{prod.name}</span>
                    <span className="text-xs text-text-secondary">
                      {prod.brand ? `${prod.brand} · ` : ''}
                      {prod.default_unit_code ?? ''}
                    </span>
                  </button>
                </li>
              ))}
            </ul>
          ) : null}
        </div>
      ) : null}

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
        <FormField id="inv-name" label="Food Name" required error={errors.name?.message}>
          <Input
            id="inv-name"
            placeholder="e.g., Organic Whole Milk"
            hasError={Boolean(errors.name)}
            {...register('name')}
          />
        </FormField>

        <FormField
          id="inv-category"
          label="Category"
          required
          error={errors.category_id?.message}
        >
          <Select
            id="inv-category"
            hasError={Boolean(errors.category_id)}
            {...register('category_id')}
          >
            <option value="">Select category...</option>
            {categories.map((cat) => (
              <option key={cat.id} value={cat.id}>
                {cat.name}
              </option>
            ))}
          </Select>
        </FormField>
      </div>

      {mode === 'create' ? (
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
          <FormField id="inv-quantity" label="Quantity" required error={errors.quantity?.message}>
            <Input
              id="inv-quantity"
              type="number"
              step="any"
              min="0.001"
              hasError={Boolean(errors.quantity)}
              {...register('quantity')}
            />
          </FormField>

          <FormField id="inv-unit" label="Measurement Unit" required error={errors.unit?.message}>
            <Select id="inv-unit" hasError={Boolean(errors.unit)} {...register('unit')}>
              <option value="">Select unit...</option>
              {units.map((u) => (
                <option key={u.code} value={u.code}>
                  {u.name} ({u.code})
                </option>
              ))}
            </Select>
          </FormField>
        </div>
      ) : null}

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
        <div className="space-y-2">
          <FormField
            id="inv-storage-location"
            label="Storage Location"
            error={errors.storage_location_id?.message}
          >
            <Select
              id="inv-storage-location"
              hasError={Boolean(errors.storage_location_id)}
              {...register('storage_location_id')}
            >
              <option value="">Unspecified</option>
              {locations.map((loc) => (
                <option key={loc.id} value={loc.id}>
                  {loc.name} ({STORAGE_LOCATION_TYPE_LABELS[loc.storage_type]})
                </option>
              ))}
            </Select>
          </FormField>
          <button
            type="button"
            onClick={() => setShowNewLocation((prev) => !prev)}
            className="inline-flex items-center gap-1 text-xs font-medium text-primary hover:underline"
          >
            <Plus className="h-3.5 w-3.5" aria-hidden="true" />
            <span>{showNewLocation ? 'Cancel new location' : 'Add storage location'}</span>
          </button>

          {showNewLocation ? (
            <div className="space-y-2 rounded-control border border-border bg-background p-3">
              <Input
                aria-label="New storage location name"
                placeholder="e.g., Kitchen Fridge"
                value={newLocName}
                onChange={(e) => setNewLocName(e.target.value)}
              />
              <div className="flex gap-2">
                <Select
                  aria-label="New storage location type"
                  value={newLocType}
                  onChange={(e) => setNewLocType(e.target.value as StorageLocationType)}
                >
                  {STORAGE_LOCATION_TYPES.map((t) => (
                    <option key={t} value={t}>
                      {STORAGE_LOCATION_TYPE_LABELS[t]}
                    </option>
                  ))}
                </Select>
                <Button
                  type="button"
                  size="sm"
                  onClick={handleCreateStorageLocation}
                  isLoading={createLocation.isPending}
                >
                  Add
                </Button>
              </div>
            </div>
          ) : null}
        </div>

        <FormField
          id="inv-storage-condition"
          label="Storage Condition"
          hint="Used by Expiry Intelligence when evaluating shelf-life."
          error={errors.storage_condition?.message}
        >
          <Select
            id="inv-storage-condition"
            hasError={Boolean(errors.storage_condition)}
            {...register('storage_condition')}
          >
            {STORAGE_CONDITIONS.map((cond) => (
              <option key={cond} value={cond}>
                {STORAGE_CONDITION_LABELS[cond]}
              </option>
            ))}
          </Select>
        </FormField>
      </div>

      <fieldset className="rounded-control border border-border bg-background/60 p-4">
        <legend className="px-2 text-xs font-semibold uppercase tracking-wider text-text-secondary">
          Dates & Package Labels (Kept Distinct from Estimated Shelf-Life)
        </legend>
        <div className="mt-2 grid grid-cols-1 gap-4 sm:grid-cols-2">
          <FormField
            id="inv-package-date"
            label="Printed Package Date"
            hint="Date printed on the food package (YYYY-MM-DD)."
            error={errors.package_date?.message}
          >
            <Input
              id="inv-package-date"
              type="date"
              hasError={Boolean(errors.package_date)}
              {...register('package_date')}
            />
          </FormField>

          <FormField
            id="inv-package-date-type"
            label="Package Date Type"
            hint="Leave as Unknown if label wording is unclear."
            error={errors.package_date_type?.message}
          >
            <Select
              id="inv-package-date-type"
              hasError={Boolean(errors.package_date_type)}
              {...register('package_date_type')}
            >
              {PACKAGE_DATE_TYPES.map((dt) => (
                <option key={dt} value={dt}>
                  {PACKAGE_DATE_TYPE_LABELS[dt]}
                </option>
              ))}
            </Select>
          </FormField>

          <FormField
            id="inv-purchase-date"
            label="Purchase Date"
            error={errors.purchase_date?.message}
          >
            <Input
              id="inv-purchase-date"
              type="date"
              hasError={Boolean(errors.purchase_date)}
              {...register('purchase_date')}
            />
          </FormField>

          <FormField
            id="inv-opened-at"
            label="Opened Date"
            hint="If the package has already been opened."
            error={errors.opened_at?.message}
          >
            <Input
              id="inv-opened-at"
              type="date"
              hasError={Boolean(errors.opened_at)}
              {...register('opened_at')}
            />
          </FormField>
        </div>
      </fieldset>

      <FormField id="inv-notes" label="Notes" error={errors.notes?.message}>
        <Textarea
          id="inv-notes"
          placeholder="Optional storage notes, brand, or batch context..."
          hasError={Boolean(errors.notes)}
          {...register('notes')}
        />
      </FormField>

      <div className="flex flex-wrap justify-end gap-3 border-t border-border pt-4">
        {onCancel ? (
          <Button type="button" variant="secondary" onClick={onCancel}>
            Cancel
          </Button>
        ) : null}
        <Button type="submit" isLoading={isSubmitting} loadingLabel="Saving...">
          {submitLabel ?? (mode === 'create' ? 'Save Food Item' : 'Save Changes')}
        </Button>
      </div>
    </form>
  );
}
