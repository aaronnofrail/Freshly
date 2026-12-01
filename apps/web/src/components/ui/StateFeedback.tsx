import * as React from 'react';
import { AlertTriangle, Info, RefreshCw, ShieldAlert } from 'lucide-react';
import { Button } from './Button';

export function LoadingSkeleton({
  rows = 3,
  label = 'Loading content',
}: {
  rows?: number;
  label?: string;
}) {
  return (
    <div
      role="status"
      aria-busy="true"
      aria-label={label}
      className="space-y-3 rounded-card border border-border bg-surface/90 p-5 shadow-card backdrop-blur"
    >
      <span className="sr-only">{label}</span>
      {Array.from({ length: rows }).map((_, idx) => (
        <div key={idx} className="space-y-2">
          <div className="h-4 w-1/3 animate-pulse rounded bg-background" />
          <div className="h-3 w-2/3 animate-pulse rounded bg-background" />
        </div>
      ))}
    </div>
  );
}

export function EmptyState({
  title,
  description,
  icon,
  action,
}: {
  title: string;
  description: string;
  icon?: React.ReactNode;
  action?: React.ReactNode;
}) {
  return (
    <div
      role="status"
      className="flex flex-col items-center justify-center rounded-card border border-border bg-surface/90 px-6 py-10 text-center shadow-card backdrop-blur"
    >
      {icon ? <div className="mb-3 text-text-secondary">{icon}</div> : null}
      <h3 className="font-display text-base font-semibold text-text-primary">{title}</h3>
      <p className="mt-1.5 max-w-md text-sm text-text-secondary">{description}</p>
      {action ? <div className="mt-5 flex flex-wrap justify-center gap-3">{action}</div> : null}
    </div>
  );
}

export function ErrorState({
  title = 'Unable to load data',
  message,
  onRetry,
  isForbidden = false,
}: {
  title?: string;
  message: string;
  onRetry?: () => void;
  isForbidden?: boolean;
}) {
  return (
    <div
      role="alert"
      className="rounded-card border border-error/40 bg-[#FDF2F1]/95 p-5 text-text-primary shadow-card backdrop-blur"
    >
      <div className="flex items-start gap-3">
        {isForbidden ? (
          <ShieldAlert className="mt-0.5 h-5 w-5 shrink-0 text-error" aria-hidden="true" />
        ) : (
          <AlertTriangle className="mt-0.5 h-5 w-5 shrink-0 text-error" aria-hidden="true" />
        )}
        <div className="min-w-0 flex-1">
          <h3 className="font-display text-sm font-semibold text-[#942F27]">{title}</h3>
          <p className="mt-1 text-sm text-text-primary">{message}</p>
          {onRetry ? (
            <div className="mt-3">
              <Button variant="secondary" size="sm" onClick={onRetry}>
                <RefreshCw className="h-3.5 w-3.5" aria-hidden="true" />
                <span>Retry</span>
              </Button>
            </div>
          ) : null}
        </div>
      </div>
    </div>
  );
}

export function FoodSafetyDisclaimer({ compact = false }: { compact?: boolean }) {
  return (
    <div
      className={`flex items-start gap-2.5 rounded-control border border-info/30 bg-[#EFF5F9] text-xs text-[#2B4960] ${
        compact ? 'px-3 py-2' : 'px-4 py-3'
      }`}
    >
      <Info className="mt-0.5 h-4 w-4 shrink-0 text-info" aria-hidden="true" />
      <p>
        <strong>Decision support only:</strong> Freshly expiry priorities and shelf-life estimates
        are informational guides based on recorded dates and rules. They are not food safety
        certifications. Always inspect food before consumption.
      </p>
    </div>
  );
}
