'use client';

import React, { useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { AlertTriangle, CheckCircle2, Eraser, FileText, Sparkles, XCircle } from 'lucide-react';
import type {
  ConfirmScanRequest,
  PackageDateType,
  ScanCandidate,
  ScanSessionDetail,
  StorageCondition,
} from '@/lib/api/types';
import {
  useFoodCategories,
  useMeasurementUnits,
  useStorageLocations,
} from '@/lib/api/hooks';
import {
  PACKAGE_DATE_TYPES,
  STORAGE_CONDITIONS,
  confirmScanSchema,
} from '@/lib/validation/schemas';
import {
  PACKAGE_DATE_TYPE_LABELS,
  STORAGE_CONDITION_LABELS,
  STORAGE_LOCATION_TYPE_LABELS,
} from '@/lib/utils/format';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';
import { FormField, Input, Select, Textarea } from '@/components/ui/Field';
import { Button } from '@/components/ui/Button';
import { FoodSafetyDisclaimer, LoadingSkeleton } from '@/components/ui/StateFeedback';

interface ReviewFormValues {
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
}

export interface ScanCandidateReviewProps {
  session: ScanSessionDetail;
  isConfirming: boolean;
  isCancelling: boolean;
  onConfirm: (payload: ConfirmScanRequest) => Promise<void>;
  onCancelScan: () => Promise<void>;
}

function normalizeDateInput(val?: string | null): string {
  if (!val) return '';
  const m = /^(\d{4}-\d{2}-\d{2})/.exec(val.trim());
  return m?.[1] ?? '';
}

export function ScanCandidateReview({
  session,
  isConfirming,
  isCancelling,
  onConfirm,
  onCancelScan,
}: ScanCandidateReviewProps) {
  const categoriesQuery = useFoodCategories();
  const unitsQuery = useMeasurementUnits();
  const locationsQuery = useStorageLocations(session.household_id);

  const categories = useMemo(
    () => categoriesQuery.data?.data ?? [],
    [categoriesQuery.data],
  );
  const units = useMemo(() => unitsQuery.data?.data ?? [], [unitsQuery.data]);
  const locations = locationsQuery.data?.data ?? [];

  const candidates = useMemo(() => session.candidates ?? [], [session.candidates]);
  const [selectedCandidateId, setSelectedCandidateId] = useState<string>(
    candidates[0]?.id ?? '',
  );
  const [reviewConfirmed, setReviewConfirmed] = useState(false);
  const [confirmCheckboxError, setConfirmCheckboxError] = useState('');

  const selectedCandidate: ScanCandidate | undefined = useMemo(
    () => candidates.find((c) => c.id === selectedCandidateId) ?? candidates[0],
    [candidates, selectedCandidateId],
  );

  const resolveCategoryId = React.useCallback(
    (candidate?: ScanCandidate): string => {
      if (candidate?.suggested_category_id) {
        return candidate.suggested_category_id;
      }
      if (candidate?.suggested_category) {
        const lower = candidate.suggested_category.toLowerCase();
        const match = categories.find(
          (c) => c.name.toLowerCase() === lower || c.slug.toLowerCase() === lower,
        );
        if (match) return match.id;
      }
      return categories[0]?.id ?? '';
    },
    [categories],
  );

  const resolveUnit = React.useCallback(
    (candidate?: ScanCandidate): string => {
      if (candidate?.suggested_unit) {
        const match = units.find(
          (u) => u.code.toLowerCase() === candidate.suggested_unit?.toLowerCase(),
        );
        if (match) return match.code;
      }
      return units[0]?.code ?? '';
    },
    [units],
  );

  const {
    register,
    handleSubmit,
    reset,
    setValue,
    formState: { errors },
  } = useForm<ReviewFormValues>({
    resolver: zodResolver(confirmScanSchema),
    defaultValues: {
      name: selectedCandidate?.suggested_name ?? '',
      category_id: resolveCategoryId(selectedCandidate),
      quantity: selectedCandidate?.suggested_quantity ?? 1,
      unit: resolveUnit(selectedCandidate),
      storage_location_id: '',
      storage_condition: 'UNKNOWN',
      purchase_date: '',
      package_date: normalizeDateInput(selectedCandidate?.suggested_package_date),
      package_date_type: selectedCandidate?.suggested_package_date_type ?? 'UNKNOWN',
      opened_at: '',
      notes: '',
    },
  });

  const resolvedCategoryId = resolveCategoryId(selectedCandidate);
  const resolvedUnit = resolveUnit(selectedCandidate);
  const candidateSyncKey = JSON.stringify({
    id: selectedCandidate?.id ?? '',
    name: selectedCandidate?.suggested_name ?? '',
    category_id: resolvedCategoryId,
    quantity: selectedCandidate?.suggested_quantity ?? 1,
    unit: resolvedUnit,
    package_date: normalizeDateInput(selectedCandidate?.suggested_package_date),
    package_date_type: selectedCandidate?.suggested_package_date_type ?? 'UNKNOWN',
  });
  const lastSyncedCandidateKeyRef = React.useRef<string | null>(null);

  useEffect(() => {
    if (!selectedCandidate && categories.length === 0 && units.length === 0) return;
    if (lastSyncedCandidateKeyRef.current === candidateSyncKey) return;
    lastSyncedCandidateKeyRef.current = candidateSyncKey;
    reset({
      name: selectedCandidate?.suggested_name ?? '',
      category_id: resolvedCategoryId,
      quantity: selectedCandidate?.suggested_quantity ?? 1,
      unit: resolvedUnit,
      storage_location_id: '',
      storage_condition: 'UNKNOWN',
      purchase_date: '',
      package_date: normalizeDateInput(selectedCandidate?.suggested_package_date),
      package_date_type: selectedCandidate?.suggested_package_date_type ?? 'UNKNOWN',
      opened_at: '',
      notes: '',
    });
    setReviewConfirmed(false);
    setConfirmCheckboxError('');
  }, [
    selectedCandidate,
    categories.length,
    units.length,
    resolvedCategoryId,
    resolvedUnit,
    candidateSyncKey,
    reset,
  ]);

  if (categoriesQuery.isLoading || unitsQuery.isLoading || locationsQuery.isLoading) {
    return <LoadingSkeleton rows={4} label="Loading review form options" />;
  }

  const uncertainFields = new Set(
    (selectedCandidate?.uncertain_fields ?? []).map((f) => f.toLowerCase()),
  );

  const isFieldUncertain = (...aliases: string[]) =>
    aliases.some((alias) => uncertainFields.has(alias.toLowerCase()));

  const confidencePercent =
    selectedCandidate !== undefined ? Math.round(selectedCandidate.confidence * 100) : null;

  const submitReviewed = async (values: ReviewFormValues) => {
    if (!reviewConfirmed) {
      setConfirmCheckboxError(
        'Please confirm that you have reviewed the extracted candidate details before saving.',
      );
      return;
    }
    setConfirmCheckboxError('');

    await onConfirm({
      candidate_id: selectedCandidate?.id ?? null,
      name: values.name.trim(),
      category_id: values.category_id,
      quantity: Number(values.quantity),
      unit: values.unit,
      storage_location_id: values.storage_location_id || null,
      storage_condition: values.storage_condition,
      purchase_date: values.purchase_date?.trim() || null,
      package_date: values.package_date?.trim() || null,
      package_date_type: values.package_date_type,
      opened_at: values.opened_at?.trim() ? `${values.opened_at.trim()}T00:00:00Z` : null,
      notes: values.notes?.trim() || null,
    });
  };

  return (
    <div className="space-y-6">
      {/* Unconfirmed Candidate Banner */}
      <div
        role="status"
        className="rounded-card border border-warning/50 bg-[#FEF7EC] p-4 text-[#734409]"
      >
        <div className="flex flex-wrap items-start justify-between gap-3">
          <div className="flex items-start gap-2.5">
            <Sparkles className="mt-0.5 h-5 w-5 shrink-0 text-warning" aria-hidden="true" />
            <div className="space-y-1">
              <p className="font-display text-sm font-bold">
                Review Required — Unconfirmed Scan Candidate
              </p>
              <p className="text-xs">
                AI scan output is a draft suggestion only and has <strong>not</strong> been saved
                to your household inventory. Inspect every field, clear or fix uncertain values,
                and confirm explicitly to save.
              </p>
            </div>
          </div>
          {confidencePercent !== null ? (
            <span className="rounded-control-sm border border-warning/40 bg-surface px-2.5 py-1 font-mono text-xs font-semibold text-text-primary">
              Extraction confidence: {confidencePercent}%
            </span>
          ) : null}
        </div>
        {confidencePercent !== null ? (
          <p className="mt-2 text-[11px]">
            Note: Extraction confidence reflects OCR/recognition certainty only — never food safety.
          </p>
        ) : null}
      </div>

      {/* Candidate Picker & Extracted OCR Text */}
      {candidates.length > 0 ? (
        <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
          {candidates.length > 1 ? (
            <Card>
              <CardHeader>
                <CardTitle>Detected Candidates ({candidates.length})</CardTitle>
                <CardDescription>
                  Select the closest candidate to pre-fill the review form below.
                </CardDescription>
              </CardHeader>
              <CardContent className="space-y-2">
                {candidates.map((cand) => {
                  const isSelected = cand.id === selectedCandidate?.id;
                  return (
                    <button
                      key={cand.id}
                      type="button"
                      onClick={() => setSelectedCandidateId(cand.id)}
                      className={`flex w-full items-center justify-between rounded-control border p-3 text-left text-sm transition-colors ${
                        isSelected
                          ? 'border-primary bg-[#EAF1EC] font-semibold text-primary'
                          : 'border-border bg-surface text-text-primary hover:bg-background'
                      }`}
                    >
                      <span>{cand.suggested_name}</span>
                      <span className="font-mono text-xs text-text-secondary">
                        {Math.round(cand.confidence * 100)}%
                      </span>
                    </button>
                  );
                })}
              </CardContent>
            </Card>
          ) : null}

          {selectedCandidate?.extracted_text ? (
            <Card className={candidates.length === 1 ? 'lg:col-span-2' : ''}>
              <CardHeader className="flex flex-row items-center gap-2">
                <FileText className="h-4 w-4 text-text-secondary" aria-hidden="true" />
                <div>
                  <CardTitle>Extracted Package Text (Unverified OCR)</CardTitle>
                  <CardDescription>
                    Raw text detected from your image. Compare with your physical package.
                  </CardDescription>
                </div>
              </CardHeader>
              <CardContent>
                <pre className="max-h-36 overflow-y-auto whitespace-pre-wrap rounded-control border border-border bg-background p-3 font-mono text-xs text-text-primary">
                  {selectedCandidate.extracted_text}
                </pre>
              </CardContent>
            </Card>
          ) : null}
        </div>
      ) : (
        <div className="rounded-card border border-warning/40 bg-[#FEF7EC] p-4 text-sm text-[#734409]">
          <div className="flex items-start gap-2.5">
            <AlertTriangle className="mt-0.5 h-5 w-5 shrink-0 text-warning" aria-hidden="true" />
            <div>
              <p className="font-semibold">No usable candidate could be extracted</p>
              <p className="mt-1 text-xs">
                Recognition did not find a confident food name or date. You can still enter the
                details below and save, or switch to standard manual entry.
              </p>
            </div>
          </div>
        </div>
      )}

      {/* Uncertain Fields Summary */}
      {selectedCandidate?.uncertain_fields && selectedCandidate.uncertain_fields.length > 0 ? (
        <div
          role="alert"
          className="rounded-control border border-warning/50 bg-[#FEF7EC] px-4 py-3 text-xs text-[#734409]"
        >
          <p className="font-semibold">
            Uncertain fields flagged by recognition:{' '}
            <span className="font-mono">
              {selectedCandidate.uncertain_fields.join(', ')}
            </span>
          </p>
          <p className="mt-1">
            Verify these values carefully or use the &ldquo;Clear&rdquo; button to remove
            incorrect suggestions before confirming.
          </p>
        </div>
      ) : null}

      {/* Editable Confirmation Form */}
      <Card>
        <CardHeader>
          <CardTitle>Verify & Edit Inventory Details</CardTitle>
          <CardDescription>
            All fields are editable. Nothing is added to your household inventory until you
            confirm below.
          </CardDescription>
        </CardHeader>
        <CardContent>
          <form onSubmit={handleSubmit(submitReviewed)} className="space-y-5" noValidate>
            <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
              <div className="space-y-1">
                <div className="flex items-center justify-between gap-2">
                  <span className="text-xs font-medium text-warning">
                    {isFieldUncertain('name', 'suggested_name') ? 'Uncertain candidate' : ''}
                  </span>
                  <button
                    type="button"
                    onClick={() => setValue('name', '', { shouldValidate: true })}
                    className="inline-flex items-center gap-1 text-xs font-medium text-text-secondary hover:text-error"
                  >
                    <Eraser className="h-3 w-3" aria-hidden="true" />
                    <span>Clear name</span>
                  </button>
                </div>
                <FormField id="scan-name" label="Food Name" required error={errors.name?.message}>
                  <Input
                    id="scan-name"
                    hasError={Boolean(errors.name)}
                    {...register('name')}
                  />
                </FormField>
              </div>

              <div className="space-y-1">
                <div className="flex items-center justify-between gap-2">
                  <span className="text-xs font-medium text-warning">
                    {isFieldUncertain('category', 'category_id', 'suggested_category')
                      ? 'Uncertain category'
                      : ''}
                  </span>
                </div>
                <FormField
                  id="scan-category"
                  label="Category"
                  required
                  error={errors.category_id?.message}
                >
                  <Select
                    id="scan-category"
                    hasError={Boolean(errors.category_id)}
                    {...register('category_id')}
                  >
                    <option value="">Select category...</option>
                    {categories.map((c) => (
                      <option key={c.id} value={c.id}>
                        {c.name}
                      </option>
                    ))}
                  </Select>
                </FormField>
              </div>
            </div>

            <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
              <FormField
                id="scan-quantity"
                label="Quantity"
                required
                error={errors.quantity?.message}
              >
                <Input
                  id="scan-quantity"
                  type="number"
                  step="any"
                  min="0.001"
                  hasError={Boolean(errors.quantity)}
                  {...register('quantity')}
                />
              </FormField>

              <FormField
                id="scan-unit"
                label="Measurement Unit"
                required
                error={errors.unit?.message}
              >
                <Select id="scan-unit" hasError={Boolean(errors.unit)} {...register('unit')}>
                  <option value="">Select unit...</option>
                  {units.map((u) => (
                    <option key={u.code} value={u.code}>
                      {u.name} ({u.code})
                    </option>
                  ))}
                </Select>
              </FormField>
            </div>

            <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
              <FormField
                id="scan-storage-location"
                label="Storage Location"
                error={errors.storage_location_id?.message}
              >
                <Select
                  id="scan-storage-location"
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

              <FormField
                id="scan-storage-condition"
                label="Storage Condition"
                error={errors.storage_condition?.message}
              >
                <Select
                  id="scan-storage-condition"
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

            <div className="rounded-control border border-border bg-background p-4">
              <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
                <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">
                  Candidate Package Date Information
                </p>
                <button
                  type="button"
                  onClick={() => {
                    setValue('package_date', '');
                    setValue('package_date_type', 'UNKNOWN');
                  }}
                  className="inline-flex items-center gap-1 text-xs font-medium text-text-secondary hover:text-error"
                >
                  <Eraser className="h-3 w-3" aria-hidden="true" />
                  <span>Clear extracted date</span>
                </button>
              </div>
              {isFieldUncertain('package_date', 'suggested_package_date', 'package_date_type') ? (
                <p className="mb-3 text-xs font-medium text-[#8F550C]">
                  Package date or date type was flagged as uncertain. Clear it if unreadable —
                  Expiry Intelligence will treat missing dates as Unknown safely.
                </p>
              ) : null}

              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <FormField
                  id="scan-package-date"
                  label="Printed Package Date"
                  error={errors.package_date?.message}
                >
                  <Input
                    id="scan-package-date"
                    type="date"
                    hasError={Boolean(errors.package_date)}
                    {...register('package_date')}
                  />
                </FormField>

                <FormField
                  id="scan-package-date-type"
                  label="Package Date Type"
                  error={errors.package_date_type?.message}
                >
                  <Select
                    id="scan-package-date-type"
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
              </div>
            </div>

            <FormField id="scan-notes" label="Notes" error={errors.notes?.message}>
              <Textarea
                id="scan-notes"
                placeholder="Optional notes..."
                hasError={Boolean(errors.notes)}
                {...register('notes')}
              />
            </FormField>

            <FoodSafetyDisclaimer compact />

            {/* Explicit confirmation checkbox */}
            <div className="rounded-control border border-border bg-background p-3.5">
              <label className="flex cursor-pointer items-start gap-2.5 text-sm text-text-primary">
                <input
                  type="checkbox"
                  checked={reviewConfirmed}
                  onChange={(e) => {
                    setReviewConfirmed(e.target.checked);
                    if (e.target.checked) setConfirmCheckboxError('');
                  }}
                  className="mt-1 h-4 w-4 rounded border-border text-primary focus:ring-primary"
                />
                <span>
                  I have reviewed the candidate values above and confirm they should be added to my
                  household inventory.
                </span>
              </label>
              {confirmCheckboxError ? (
                <p role="alert" className="mt-2 text-xs font-medium text-error">
                  {confirmCheckboxError}
                </p>
              ) : null}
            </div>

            <div className="flex flex-wrap items-center justify-between gap-3 border-t border-border pt-4">
              <div className="flex flex-wrap gap-2">
                <Button
                  type="button"
                  variant="destructive"
                  onClick={() => void onCancelScan()}
                  isLoading={isCancelling}
                  loadingLabel="Cancelling..."
                >
                  <XCircle className="h-4 w-4" aria-hidden="true" />
                  <span>Reject & Cancel Scan</span>
                </Button>
                <Link
                  href="/inventory/new"
                  className="inline-flex h-10 items-center justify-center rounded-control border border-border bg-surface px-4 text-sm font-medium text-text-primary hover:bg-background"
                >
                  Switch to Manual Entry
                </Link>
              </div>

              <Button
                type="submit"
                isLoading={isConfirming}
                loadingLabel="Saving..."
              >
                <CheckCircle2 className="h-4 w-4" aria-hidden="true" />
                <span>Confirm & Add to Inventory</span>
              </Button>
            </div>
          </form>
        </CardContent>
      </Card>
    </div>
  );
}
