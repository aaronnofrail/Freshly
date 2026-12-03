import React from 'react';

export type DemoPreviewStatus = 'checking' | 'ready' | 'unavailable';

interface DemoPhoneFrameProps {
  frameRef: React.RefObject<HTMLIFrameElement | null>;
  frameKey: number;
  status: DemoPreviewStatus;
}

export function DemoPhoneFrame({
  frameRef,
  frameKey,
  status,
}: DemoPhoneFrameProps) {
  return (
    <section
      aria-label="Freshly mobile app preview"
      className="demo-card-pop demo-card-pop--delayed order-1 min-w-0 md:order-2"
    >
      <div
        role="region"
        aria-label="Phone preview; scroll horizontally on narrow screens"
        tabIndex={0}
        className="overflow-x-auto overscroll-x-contain min-[440px]:overflow-x-visible"
      >
        <div className="flex w-max min-w-full justify-center">
          <div
            data-testid="demo-phone-frame"
            className="flex h-[730px] w-[414px] shrink-0 flex-col overflow-hidden rounded-[2.4rem] border-[9px] border-ink bg-background shadow-[0_12px_28px_rgba(30,40,35,0.16),0_3px_8px_rgba(30,40,35,0.08)] ring-1 ring-white/70"
          >
            <div
              aria-hidden="true"
              className="relative flex h-8 shrink-0 items-center justify-between bg-background px-5 pt-1 font-mono text-[10px] font-semibold text-ink"
            >
              <span>9:09</span>
              <span className="absolute left-1/2 top-1.5 h-4 w-[76px] -translate-x-1/2 rounded-full bg-ink" />
              <span>Wi-Fi · 67%</span>
            </div>

            <div className="relative min-h-0 flex-1 overflow-hidden bg-background">
              {status === 'ready' ? (
                <iframe
                  key={frameKey}
                  ref={frameRef}
                  title="Freshly interactive app preview"
                  src="/mobile-preview/index.html"
                  className="h-full w-full border-0 bg-background"
                />
              ) : status === 'checking' ? (
                <div
                  role="status"
                  aria-busy="true"
                  className="flex h-full flex-col items-center justify-center gap-3 px-6 text-center"
                >
                  <span className="h-8 w-8 animate-pulse rounded-full bg-secondary/60" />
                  <p className="text-sm font-medium text-text-secondary">
                    Preparing Freshly preview…
                  </p>
                </div>
              ) : (
                <div
                  role="alert"
                  className="flex h-full flex-col items-center justify-center gap-3 px-6 text-center"
                >
                  <h2 className="font-display text-lg font-bold text-ink">
                    Preview is not ready
                  </h2>
                  <p className="text-sm leading-relaxed text-text-secondary">
                    Build the web app before starting the demo.
                  </p>
                  <code className="rounded-control bg-white px-3 py-2 text-xs text-primary">
                    pnpm preview:prepare
                  </code>
                </div>
              )}
            </div>

            <div
              aria-hidden="true"
              className="flex h-5 shrink-0 items-center justify-center bg-background"
            >
              <span className="h-1 w-20 rounded-full bg-ink/35" />
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
