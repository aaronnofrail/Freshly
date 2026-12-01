import * as React from 'react';
import { AlertCircle, CheckCircle2, Clock, HelpCircle } from 'lucide-react';
import type { ExpiryPriority } from '@/lib/api/types';

export type SemanticStatus =
  | ExpiryPriority
  | 'FRESH'
  | 'EXPIRING_SOON'
  | 'EXPIRED';

interface StatusConfig {
  label: string;
  description: string;
  containerClass: string;
  Icon: React.ComponentType<{ className?: string; 'aria-hidden'?: boolean }>;
}

const STATUS_MAP: Record<SemanticStatus, StatusConfig> = {
  URGENT_ATTENTION: {
    label: 'Urgent Attention',
    description: 'Requires immediate attention based on recorded dates and rules.',
    containerClass: 'border-error/40 bg-[#FDF2F1] text-[#942F27]',
    Icon: AlertCircle,
  },
  EXPIRED: {
    label: 'Expired / Urgent',
    description: 'Past reference date; review item condition carefully.',
    containerClass: 'border-error/40 bg-[#FDF2F1] text-[#942F27]',
    Icon: AlertCircle,
  },
  CONSUME_SOON: {
    label: 'Consume Soon',
    description: 'Prioritize for consumption soon.',
    containerClass: 'border-warning/40 bg-[#FEF7EC] text-[#8F550C]',
    Icon: Clock,
  },
  EXPIRING_SOON: {
    label: 'Expiring Soon',
    description: 'Approaching reference date; prioritize for consumption.',
    containerClass: 'border-warning/40 bg-[#FEF7EC] text-[#8F550C]',
    Icon: Clock,
  },
  NORMAL: {
    label: 'Normal',
    description: 'No urgent priority signal from available information.',
    containerClass: 'border-success/40 bg-[#EEF7F2] text-[#1D593A]',
    Icon: CheckCircle2,
  },
  FRESH: {
    label: 'Fresh',
    description: 'Within normal shelf-life reference window.',
    containerClass: 'border-success/40 bg-[#EEF7F2] text-[#1D593A]',
    Icon: CheckCircle2,
  },
  UNKNOWN: {
    label: 'Unknown',
    description: 'Insufficient or conflicting information — not assumed safe or normal.',
    containerClass: 'border-info/40 bg-[#EFF5F9] text-[#32546E]',
    Icon: HelpCircle,
  },
};

export interface StatusBadgeProps {
  status: SemanticStatus;
  showHint?: boolean;
  className?: string;
}

export function StatusBadge({ status, showHint = false, className = '' }: StatusBadgeProps) {
  const config = STATUS_MAP[status] ?? STATUS_MAP.UNKNOWN;
  const { Icon } = config;

  return (
    <span
      data-status={status}
      aria-label={`Priority status: ${config.label}. ${config.description}`}
      title={config.description}
      className={`inline-flex items-center gap-1.5 rounded-control-sm border px-2.5 py-1 text-xs font-semibold tracking-tight ${config.containerClass} ${className}`}
    >
      <Icon className="h-3.5 w-3.5 shrink-0" aria-hidden={true} />
      <span>{config.label}</span>
      {showHint && status === 'UNKNOWN' ? (
        <span className="sr-only"> (Needs more date or storage details)</span>
      ) : null}
    </span>
  );
}
