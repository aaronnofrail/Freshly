'use client';

import * as React from 'react';
import { CardVariantContext, useCardVariant, type CardVariant } from './Card';

const EYEBROW_TONE_CLASSES: Record<CardVariant, string> = {
  solid: 'text-text-secondary',
  glass: 'text-text-secondary',
  highlight: 'text-ink/80',
  ink: 'text-[#C7D3CA]',
};

const METRIC_TONE_CLASSES: Record<CardVariant, string> = {
  solid: 'text-text-primary',
  glass: 'text-text-primary',
  highlight: 'text-ink',
  ink: 'text-white',
};

export function BentoEyebrow({
  className = '',
  children,
  ...props
}: React.HTMLAttributes<HTMLParagraphElement>) {
  const variant = useCardVariant();
  return (
    <p
      className={`font-mono text-[11px] font-semibold uppercase tracking-[0.09em] ${EYEBROW_TONE_CLASSES[variant]} ${className}`}
      {...props}
    >
      {children}
    </p>
  );
}

export function BentoMetric({
  className = '',
  children,
  ...props
}: React.HTMLAttributes<HTMLParagraphElement>) {
  const variant = useCardVariant();
  return (
    <p
      className={`font-display text-4xl font-bold leading-[1.05] tracking-[-0.03em] tabular-nums sm:text-5xl ${METRIC_TONE_CLASSES[variant]} ${className}`}
      {...props}
    >
      {children}
    </p>
  );
}

export function BentoInset({
  className = '',
  children,
  ...props
}: React.HTMLAttributes<HTMLDivElement>) {
  return (
    <CardVariantContext.Provider value="solid">
      <div
        className={`rounded-inset border border-border/80 bg-surface p-4 text-text-primary shadow-sm ${className}`}
        {...props}
      >
        {children}
      </div>
    </CardVariantContext.Provider>
  );
}

export type DotMeterTone = 'primary' | 'accent' | 'warning' | 'error' | 'ink';

const DOT_ACTIVE_TONES: Record<DotMeterTone, string> = {
  primary: 'bg-primary',
  accent: 'bg-accent',
  warning: 'bg-warning',
  error: 'bg-error',
  ink: 'bg-ink',
};

export interface DotMeterProps {
  total?: number;
  active: number;
  label: string;
  tone?: DotMeterTone;
  className?: string;
}

export function DotMeter({
  total = 5,
  active,
  label,
  tone = 'primary',
  className = '',
}: DotMeterProps) {
  const variant = useCardVariant();
  const safeTotal = Math.max(0, total);
  const safeActive = Math.max(0, Math.min(safeTotal, active));
  const inactiveClass =
    variant === 'ink'
      ? 'bg-white/20'
      : variant === 'highlight'
        ? 'bg-ink/20'
        : 'bg-border';
  const activeClass =
    variant === 'ink' && tone === 'primary' ? 'bg-accent' : DOT_ACTIVE_TONES[tone];

  return (
    <div
      role="img"
      aria-label={label}
      className={`inline-flex items-center gap-1.5 ${className}`}
    >
      {Array.from({ length: safeTotal }).map((_, idx) => {
        const isActive = idx < safeActive;
        return (
          <span
            key={idx}
            data-dot={isActive ? 'active' : 'inactive'}
            aria-hidden="true"
            className={`h-2.5 w-2.5 rounded-full transition-colors ${
              isActive ? activeClass : inactiveClass
            }`}
          />
        );
      })}
    </div>
  );
}
