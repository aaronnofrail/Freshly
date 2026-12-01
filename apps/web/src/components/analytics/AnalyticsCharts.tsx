'use client';

import React from 'react';
import { Info } from 'lucide-react';
import type {
  AnalyticsTrendBucket,
  DataCompletenessInfo,
  UnitQuantityTotal,
  WasteReasonBreakdown,
} from '@/lib/api/types';
import { WASTE_REASON_LABELS } from '@/lib/utils/format';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';

export function KpiCard({
  label,
  value,
  unit,
  context,
  dateRange,
}: {
  label: string;
  value: string | number;
  unit?: string;
  context?: string;
  dateRange?: string;
}) {
  return (
    <Card>
      <CardContent className="p-4">
        <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">
          {label}
        </p>
        <div className="mt-2 flex items-baseline gap-1.5">
          <span className="font-display text-2xl font-bold text-text-primary tabular-nums">
            {value}
          </span>
          {unit ? <span className="text-sm font-medium text-text-secondary">{unit}</span> : null}
        </div>
        {context ? <p className="mt-1 text-xs text-text-secondary">{context}</p> : null}
        {dateRange ? (
          <p className="mt-1 font-mono text-[11px] text-text-secondary tabular-nums">
            {dateRange}
          </p>
        ) : null}
      </CardContent>
    </Card>
  );
}

export function DataCompletenessBanner({ info }: { info: DataCompletenessInfo }) {
  if (info.is_complete && info.has_recorded_activity && !info.notice) {
    return null;
  }

  return (
    <div
      role="status"
      className="flex items-start gap-2.5 rounded-card border border-info/40 bg-[#EFF5F9] p-4 text-sm text-[#2B4960]"
    >
      <Info className="mt-0.5 h-4 w-4 shrink-0 text-info" aria-hidden="true" />
      <div className="space-y-1">
        <p className="font-semibold">
          {!info.has_recorded_activity
            ? 'No recorded activity in this period'
            : 'Incomplete or partial activity data'}
        </p>
        <p className="text-xs">
          {info.notice ??
            'Zero totals may reflect unrecorded transactions rather than verified zero waste. Analytics reflect only recorded inventory transactions.'}
        </p>
      </div>
    </div>
  );
}

export function UnitTotalsSummary({
  title,
  totals,
  emptyMessage,
}: {
  title: string;
  totals: UnitQuantityTotal[];
  emptyMessage: string;
}) {
  return (
    <div className="space-y-2">
      <p className="text-xs font-semibold uppercase tracking-wider text-text-secondary">{title}</p>
      {totals.length === 0 ? (
        <p className="text-sm text-text-secondary">{emptyMessage}</p>
      ) : (
        <ul className="flex flex-wrap gap-2">
          {totals.map((item) => (
            <li
              key={`${item.dimension}-${item.unit}`}
              className="rounded-control border border-border bg-background px-3 py-1.5 text-sm"
            >
              <span className="font-mono font-semibold text-text-primary tabular-nums">
                {Number(item.total_quantity.toFixed(2))} {item.unit}
              </span>
              {item.transaction_count !== undefined ? (
                <span className="ml-1.5 text-xs text-text-secondary">
                  ({item.transaction_count} {item.transaction_count === 1 ? 'event' : 'events'})
                </span>
              ) : null}
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

export function PriorityDistributionCard({
  distribution,
}: {
  distribution: {
    urgent_attention: number;
    consume_soon: number;
    normal: number;
    unknown: number;
    unevaluated: number;
  };
}) {
  const segments = [
    {
      key: 'urgent_attention',
      label: 'Urgent Attention',
      count: distribution.urgent_attention,
      barClass: 'bg-error',
      dotClass: 'bg-error',
    },
    {
      key: 'consume_soon',
      label: 'Consume Soon',
      count: distribution.consume_soon,
      barClass: 'bg-warning',
      dotClass: 'bg-warning',
    },
    {
      key: 'normal',
      label: 'Normal',
      count: distribution.normal,
      barClass: 'bg-success',
      dotClass: 'bg-success',
    },
    {
      key: 'unknown',
      label: 'Unknown',
      count: distribution.unknown,
      barClass: 'bg-info',
      dotClass: 'bg-info',
    },
    {
      key: 'unevaluated',
      label: 'Unevaluated',
      count: distribution.unevaluated,
      barClass: 'bg-secondary',
      dotClass: 'bg-secondary',
    },
  ];

  const total = segments.reduce((sum, seg) => sum + seg.count, 0);

  return (
    <Card>
      <CardHeader>
        <CardTitle>Active Inventory Priority Distribution</CardTitle>
        <CardDescription>
          Current breakdown across deterministic priority signals ({total} total active batches).
        </CardDescription>
      </CardHeader>
      <CardContent className="space-y-4">
        {total === 0 ? (
          <p className="text-sm text-text-secondary">No active items in this household yet.</p>
        ) : (
          <>
            <div
              className="flex h-4 w-full overflow-hidden rounded-full border border-border bg-background"
              role="img"
              aria-label={segments.map((s) => `${s.label}: ${s.count}`).join(', ')}
            >
              {segments.map((seg) => {
                if (seg.count === 0) return null;
                const pct = (seg.count / total) * 100;
                return (
                  <div
                    key={seg.key}
                    style={{ width: `${pct}%` }}
                    className={`${seg.barClass} transition-all`}
                    title={`${seg.label}: ${seg.count}`}
                  />
                );
              })}
            </div>

            <div className="grid grid-cols-2 gap-3 sm:grid-cols-5">
              {segments.map((seg) => (
                <div key={seg.key} className="rounded-control border border-border bg-background p-2.5">
                  <div className="flex items-center gap-1.5">
                    <span className={`h-2.5 w-2.5 rounded-full ${seg.dotClass}`} aria-hidden="true" />
                    <span className="text-xs font-medium text-text-secondary">{seg.label}</span>
                  </div>
                  <p className="mt-1 font-mono text-lg font-bold text-text-primary tabular-nums">
                    {seg.count}
                  </p>
                </div>
              ))}
            </div>
          </>
        )}
      </CardContent>
    </Card>
  );
}

export function TrendSeriesChart({
  title,
  description,
  series,
  dateRange,
  barColorClass = 'bg-primary',
}: {
  title: string;
  description: string;
  series: AnalyticsTrendBucket[];
  dateRange: string;
  barColorClass?: string;
}) {
  // Collect distinct units so incompatible dimensions/units are never summed together
  const units = Array.from(
    new Set(series.flatMap((bucket) => bucket.totals.map((t) => t.unit))),
  );
  const [selectedUnit, setSelectedUnit] = React.useState<string>(units[0] ?? '');

  React.useEffect(() => {
    if (units.length > 0 && !units.includes(selectedUnit)) {
      setSelectedUnit(units[0] ?? '');
    }
  }, [units, selectedUnit]);

  const activeUnit = units.includes(selectedUnit) ? selectedUnit : (units[0] ?? '');

  const values = series.map((bucket) => {
    const match = bucket.totals.find((t) => t.unit === activeUnit);
    return {
      key: bucket.bucket_key,
      label: bucket.label,
      value: match?.total_quantity ?? 0,
      events: match?.transaction_count ?? 0,
    };
  });

  const maxVal = Math.max(...values.map((v) => v.value), 0);

  return (
    <Card>
      <CardHeader className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <CardTitle>{title}</CardTitle>
          <CardDescription>
            {description} · Period: <span className="font-mono">{dateRange}</span>
          </CardDescription>
        </div>
        {units.length > 1 ? (
          <div className="flex items-center gap-2">
            <label htmlFor={`unit-select-${title}`} className="text-xs font-medium text-text-secondary">
              Unit:
            </label>
            <select
              id={`unit-select-${title}`}
              value={activeUnit}
              onChange={(e) => setSelectedUnit(e.target.value)}
              className="rounded-control-sm border border-border bg-surface px-2 py-1 text-xs font-medium text-text-primary"
            >
              {units.map((u) => (
                <option key={u} value={u}>
                  {u}
                </option>
              ))}
            </select>
          </div>
        ) : null}
      </CardHeader>
      <CardContent className="space-y-4">
        {series.length === 0 || units.length === 0 ? (
          <p className="text-sm text-text-secondary">
            No recorded events in this date range to plot.
          </p>
        ) : (
          <>
            <div className="space-y-2.5" aria-hidden="true">
              {values.map((item) => {
                const widthPct = maxVal > 0 ? Math.max((item.value / maxVal) * 100, item.value > 0 ? 4 : 0) : 0;
                return (
                  <div key={item.key} className="grid grid-cols-12 items-center gap-2 text-xs">
                    <span className="col-span-4 truncate font-medium text-text-secondary sm:col-span-3">
                      {item.label}
                    </span>
                    <div className="col-span-5 h-5 overflow-hidden rounded bg-background sm:col-span-7">
                      <div
                        className={`h-full rounded ${barColorClass}`}
                        style={{ width: `${widthPct}%` }}
                      />
                    </div>
                    <span className="col-span-3 text-right font-mono font-semibold text-text-primary tabular-nums sm:col-span-2">
                      {Number(item.value.toFixed(2))} {activeUnit}
                    </span>
                  </div>
                );
              })}
            </div>

            {/* Accessible data table summary for screen readers & inspection */}
            <details className="rounded-control border border-border bg-background p-3 text-xs">
              <summary className="cursor-pointer font-medium text-text-primary">
                View accessible data table ({activeUnit})
              </summary>
              <table className="mt-2 w-full text-left">
                <thead>
                  <tr className="border-b border-border text-text-secondary">
                    <th className="py-1.5 pr-3">Bucket</th>
                    <th className="py-1.5 pr-3">Quantity ({activeUnit})</th>
                    <th className="py-1.5">Events</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {values.map((v) => (
                    <tr key={v.key}>
                      <td className="py-1.5 pr-3 text-text-primary">{v.label}</td>
                      <td className="py-1.5 pr-3 font-mono tabular-nums">
                        {Number(v.value.toFixed(2))} {activeUnit}
                      </td>
                      <td className="py-1.5 font-mono tabular-nums">{v.events}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </details>
          </>
        )}
      </CardContent>
    </Card>
  );
}

export function WasteReasonBreakdownCard({
  byReason,
}: {
  byReason: WasteReasonBreakdown[];
}) {
  return (
    <Card>
      <CardHeader>
        <CardTitle>Waste Breakdown by Reason</CardTitle>
        <CardDescription>
          Recorded discard reasons grouped separately by measurement unit.
        </CardDescription>
      </CardHeader>
      <CardContent>
        {byReason.length === 0 ? (
          <p className="text-sm text-text-secondary">No recorded waste events in this period.</p>
        ) : (
          <div className="divide-y divide-border">
            {byReason.map((entry) => (
              <div
                key={entry.reason}
                className="flex flex-wrap items-center justify-between gap-2 py-3 first:pt-0 last:pb-0"
              >
                <div>
                  <p className="text-sm font-semibold text-text-primary">
                    {WASTE_REASON_LABELS[entry.reason] ?? entry.reason}
                  </p>
                  <p className="text-xs text-text-secondary">
                    {entry.transaction_count}{' '}
                    {entry.transaction_count === 1 ? 'waste event' : 'waste events'}
                  </p>
                </div>
                <div className="flex flex-wrap gap-1.5">
                  {entry.totals.map((t) => (
                    <span
                      key={`${entry.reason}-${t.unit}`}
                      className="rounded-control-sm border border-border bg-background px-2.5 py-1 font-mono text-xs font-semibold text-text-primary tabular-nums"
                    >
                      {Number(t.total_quantity.toFixed(2))} {t.unit}
                    </span>
                  ))}
                </div>
              </div>
            ))}
          </div>
        )}
      </CardContent>
    </Card>
  );
}
