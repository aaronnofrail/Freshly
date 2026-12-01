import * as React from 'react';
import { ArrowUpRight, Loader2 } from 'lucide-react';

export type ButtonVariant =
  | 'primary'
  | 'secondary'
  | 'ghost'
  | 'destructive'
  | 'highlight'
  | 'ink';
export type ButtonSize = 'sm' | 'md' | 'lg';

export interface ButtonProps extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: ButtonVariant;
  size?: ButtonSize;
  isLoading?: boolean;
  loadingLabel?: string;
  trailingArrow?: boolean;
}

const VARIANT_CLASSES: Record<ButtonVariant, string> = {
  primary:
    'bg-primary text-white border border-primary hover:bg-primary-hover active:bg-[#0c2b21] disabled:opacity-50',
  secondary:
    'bg-surface text-text-primary border border-border hover:bg-background active:bg-[#ece9e0] disabled:opacity-50',
  ghost:
    'bg-transparent text-text-primary border border-transparent hover:bg-white/60 active:bg-white/80 disabled:opacity-50',
  destructive:
    'bg-error text-white border border-error hover:bg-[#b03f37] active:bg-[#99362f] disabled:opacity-50',
  highlight:
    'bg-accent text-ink border border-accent hover:bg-accent-hover active:bg-[#d88839] disabled:opacity-50',
  ink: 'bg-ink text-white border border-ink hover:bg-[#141b17] active:bg-[#0d120f] disabled:opacity-50',
};

const ARROW_BADGE_CLASSES: Record<ButtonVariant, string> = {
  primary: 'bg-white text-primary',
  secondary: 'bg-ink text-white',
  ghost: 'bg-ink text-white',
  destructive: 'bg-white/20 text-white',
  highlight: 'bg-ink text-white',
  ink: 'bg-accent text-ink',
};

const SIZE_CLASSES: Record<ButtonSize, string> = {
  sm: 'h-8 px-3.5 text-xs rounded-full gap-1.5',
  md: 'h-10 px-5 text-sm rounded-full gap-2',
  lg: 'h-11 px-6 text-base rounded-full gap-2',
};

export const Button = React.forwardRef<HTMLButtonElement, ButtonProps>(
  (
    {
      variant = 'primary',
      size = 'md',
      isLoading = false,
      loadingLabel,
      trailingArrow = false,
      disabled,
      className = '',
      children,
      type = 'button',
      ...props
    },
    ref,
  ) => {
    const trailingPadding = trailingArrow && !isLoading ? 'pr-2' : '';

    return (
      <button
        ref={ref}
        type={type}
        disabled={disabled || isLoading}
        aria-busy={isLoading || undefined}
        className={`inline-flex items-center justify-center font-medium transition-colors focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary disabled:cursor-not-allowed ${VARIANT_CLASSES[variant]} ${SIZE_CLASSES[size]} ${trailingPadding} ${className}`}
        {...props}
      >
        {isLoading ? (
          <>
            <Loader2 className="h-4 w-4 animate-spin" aria-hidden="true" />
            <span>{loadingLabel ?? children}</span>
          </>
        ) : (
          <>
            <span>{children}</span>
            {trailingArrow ? (
              <span
                data-trailing-arrow="true"
                aria-hidden="true"
                className={`inline-flex h-[26px] w-[26px] shrink-0 items-center justify-center rounded-full ${ARROW_BADGE_CLASSES[variant]}`}
              >
                <ArrowUpRight className="h-3.5 w-3.5" aria-hidden="true" />
              </span>
            ) : null}
          </>
        )}
      </button>
    );
  },
);

Button.displayName = 'Button';
