'use client';

import React from 'react';
import { HelpCircle, RefreshCw } from 'lucide-react';
import type { ExpiryEvaluation, InventoryItem } from '@/lib/api/types';
import {
  DATE_BASIS_LABELS,
  PACKAGE_DATE_TYPE_LABELS,
  formatDateOnly,
  formatDateTime,
} from '@/lib/utils/format';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { FoodSafetyDisclaimer } from '@/components/ui/StateFeedback';

export interface ExpiryStatusCardProps {
  item: InventoryItem;
  onReevaluate?: () => void;
  isEvaluating?: boolean;
  showDisclaimer?: boolean;
}

export function ExpiryStatusCard({
  item,
  onReevaluate,
  isEvaluating = false,
  showDisclaimer = true,
}: ExpiryStatusCardProps) {
  const evaluation: ExpiryEvaluation | null | undefined = item.latest_evaluation;
  const effectivePriority = evaluation?.priority ?? item.priority ?? 'UNKNOWN';
  const isUnknown = effectivePriority === 'UNKNOWN' || evaluation?.evaluation_status === 'UNKNOWN';

  return (
    <Card>
      <CardHeader className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <CardTitle>Expiry Intelligence</CardTitle>
          <CardDescription>
            Deterministic rule-based consumption priority using recorded dates and storage context.
          </CardDescription>
        </div>
        <div className="flex items-center gap-2">
          <StatusBadge status={effectivePriority} showHint />
          {onReevaluate ? (
            <Button
              variant="secondary"
              size="sm"
              onClick={onReevaluate}
              isLoading={isEvaluating}
              loadingLabel="Evaluating..."
            >
              <RefreshCw className="h-3.5 w-3.5" aria-hidden="true" />
              <span>Re-evaluate</span>
            </Button>
          ) : null}
        </div>
      </CardHeader>

      <CardContent className="space-y-4">
        {/* Explanation block */}
        <div className="rounded-control border border-border bg-background p-4">
          <p className="text-sm font-medium text-text-primary">
            {evaluation?.explanation ??
              (effectivePriority === 'UNKNOWN'
                ? 'Not enough confirmed package or shelf-life information is available to determine a priority window.'
                : 'Evaluation summary unavailable. Trigger re-evaluation to inspect the latest rule basis.')}
          </p>
          {evaluation ? (
            <dl className="mt-3 grid grid-cols-1 gap-3 border-t border-border pt-3 text-xs sm:grid-cols-3">
              <div>
                <dt className="font-medium text-text-secondary">Date Basis</dt>
                <dd className="mt-0.5 font-semibold text-text-primary">
                  {DATE_BASIS_LABELS[evaluation.date_basis] ?? evaluation.date_basis}
                </dd>
              </div>
              <div>
                <dt className="font-medium text-text-secondary">Evaluated Target Date</dt>
                <dd className="mt-0.5 font-mono font-medium text-text-primary tabular-nums">
                  {evaluation.evaluated_date ? formatDateOnly(evaluation.evaluated_date) : 'None'}
                </dd>
              </div>
              <div>
                <dt className="font-medium text-text-secondary">Evaluated At</dt>
                <dd className="mt-0.5 font-mono text-text-primary tabular-nums">
                  {formatDateTime(evaluation.evaluated_at)}
                </dd>
              </div>
            </dl>
          ) : null}
          {evaluation?.rule_reference ? (
            <p className="mt-2 font-mono text-[11px] text-text-secondary">
              Rule reference: {evaluation.rule_reference}
              {evaluation.rule_version ? ` (v${evaluation.rule_version})` : ''}
            </p>
          ) : null}
        </div>

        {/* Explicit UNKNOWN missing-information guidance */}
        {isUnknown ? (
          <div
            role="status"
            className="rounded-control border border-info/40 bg-[#EFF5F9] p-4 text-sm text-[#2B4960]"
          >
            <div className="flex items-start gap-2.5">
              <HelpCircle className="mt-0.5 h-4 w-4 shrink-0 text-info" aria-hidden="true" />
              <div className="space-y-1.5">
                <p className="font-semibold">
                  Priority is UNKNOWN — missing or incomplete evidence
                </p>
                <p className="text-xs">
                  Freshly never assumes an item with missing or conflicting information is Normal
                  or safe. Add a printed package date, package date type, or storage location to
                  improve evaluation accuracy.
                </p>
                {evaluation?.missing_information && evaluation.missing_information.length > 0 ? (
                  <ul className="mt-1 list-disc space-y-0.5 pl-4 text-xs">
                    {evaluation.missing_information.map((missing, idx) => (
                      <li key={idx}>{missing}</li>
                    ))}
                  </ul>
                ) : null}
              </div>
            </div>
          </div>
        ) : null}

        {/* Strict separation between Package Date and Estimated Shelf-Life */}
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
          <div className="rounded-control border border-border bg-surface p-3.5">
            <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">
              Printed Package Date
            </p>
            <p className="mt-1 font-mono text-sm font-semibold text-text-primary tabular-nums">
              {item.package_date ? formatDateOnly(item.package_date) : 'Not recorded'}
            </p>
            <p className="mt-0.5 text-xs text-text-secondary">
              Type: {PACKAGE_DATE_TYPE_LABELS[item.package_date_type] ?? item.package_date_type}
            </p>
          </div>

          <div className="rounded-control border border-border bg-surface p-3.5">
            <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">
              Estimated Shelf-Life End
            </p>
            <p className="mt-1 font-mono text-sm font-semibold text-text-primary tabular-nums">
              {item.estimated_shelf_life_end
                ? formatDateOnly(item.estimated_shelf_life_end)
                : 'Not available'}
            </p>
            <p className="mt-0.5 text-xs text-text-secondary">
              System-generated estimate from storage & category rules
            </p>
          </div>
        </div>

        {showDisclaimer ? <FoodSafetyDisclaimer compact /> : null}
      </CardContent>
    </Card>
  );
}
