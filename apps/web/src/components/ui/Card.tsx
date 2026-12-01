'use client';

import * as React from 'react';

export type CardVariant = 'solid' | 'glass' | 'highlight' | 'ink';
export type CardRadius = 'card' | 'hero' | 'inset';

export const CardVariantContext = React.createContext<CardVariant>('solid');

export function useCardVariant(): CardVariant {
  return React.useContext(CardVariantContext);
}

const VARIANT_CLASSES: Record<CardVariant, string> = {
  solid: 'border-border bg-surface text-text-primary shadow-card',
  glass: 'border-white/60 bg-white/55 text-text-primary shadow-card backdrop-blur-lg',
  highlight: 'border-ink/15 bg-accent text-ink shadow-card',
  ink: 'border-white/15 bg-ink text-white shadow-card',
};

const RADIUS_CLASSES: Record<CardRadius, string> = {
  card: 'rounded-card',
  hero: 'rounded-hero',
  inset: 'rounded-inset',
};

const HEADER_BORDER_CLASSES: Record<CardVariant, string> = {
  solid: 'border-border',
  glass: 'border-white/50',
  highlight: 'border-ink/15',
  ink: 'border-white/15',
};

const TITLE_TEXT_CLASSES: Record<CardVariant, string> = {
  solid: 'text-text-primary',
  glass: 'text-text-primary',
  highlight: 'text-ink',
  ink: 'text-white',
};

const DESCRIPTION_TEXT_CLASSES: Record<CardVariant, string> = {
  solid: 'text-text-secondary',
  glass: 'text-text-secondary',
  highlight: 'text-ink/80',
  ink: 'text-[#C7D3CA]',
};

export interface CardProps extends React.HTMLAttributes<HTMLDivElement> {
  variant?: CardVariant;
  radius?: CardRadius;
}

export function Card({
  variant = 'solid',
  radius = 'card',
  className = '',
  children,
  ...props
}: CardProps) {
  return (
    <CardVariantContext.Provider value={variant}>
      <div
        data-variant={variant}
        className={`border ${RADIUS_CLASSES[radius]} ${VARIANT_CLASSES[variant]} ${className}`}
        {...props}
      >
        {children}
      </div>
    </CardVariantContext.Provider>
  );
}

export function CardHeader({
  className = '',
  children,
  ...props
}: React.HTMLAttributes<HTMLDivElement>) {
  const variant = useCardVariant();
  return (
    <div
      className={`border-b px-5 py-4 ${HEADER_BORDER_CLASSES[variant]} ${className}`}
      {...props}
    >
      {children}
    </div>
  );
}

export function CardTitle({
  className = '',
  children,
  ...props
}: React.HTMLAttributes<HTMLHeadingElement>) {
  const variant = useCardVariant();
  return (
    <h2
      className={`font-display text-base font-semibold ${TITLE_TEXT_CLASSES[variant]} ${className}`}
      {...props}
    >
      {children}
    </h2>
  );
}

export function CardDescription({
  className = '',
  children,
  ...props
}: React.HTMLAttributes<HTMLParagraphElement>) {
  const variant = useCardVariant();
  return (
    <p className={`mt-1 text-sm ${DESCRIPTION_TEXT_CLASSES[variant]} ${className}`} {...props}>
      {children}
    </p>
  );
}

export function CardContent({
  className = '',
  children,
  ...props
}: React.HTMLAttributes<HTMLDivElement>) {
  return (
    <div className={`p-5 ${className}`} {...props}>
      {children}
    </div>
  );
}
