'use client';

import React, { useEffect, useRef, useState } from 'react';
import {
  Leaf,
  RotateCcw,
} from 'lucide-react';
import {
  DemoPhoneFrame,
  type DemoPreviewStatus,
} from './DemoPhoneFrame';
import { DemoNavbar } from './DemoNavbar';

const PREVIEW_ASSETS = [
  '/mobile-preview/index.html',
  '/mobile-preview/flutter_bootstrap.js',
];

export function DemoStudio() {
  const frameRef = useRef<HTMLIFrameElement>(null);
  const [frameKey, setFrameKey] = useState(0);
  const [previewStatus, setPreviewStatus] =
    useState<DemoPreviewStatus>('checking');

  useEffect(() => {
    let active = true;

    void Promise.all(
      PREVIEW_ASSETS.map((asset) =>
        fetch(asset, { method: 'HEAD', cache: 'no-store' }),
      ),
    )
      .then((responses) => {
        if (active) {
          setPreviewStatus(
            responses.every((response) => response.ok)
              ? 'ready'
              : 'unavailable',
          );
        }
      })
      .catch(() => {
        if (active) setPreviewStatus('unavailable');
      });

    return () => {
      active = false;
    };
  }, []);

  const openDashboard = () => {
    const frameWindow = frameRef.current?.contentWindow;
    if (frameWindow) frameWindow.location.hash = '/dashboard';
  };

  const resetPreview = () => setFrameKey((current) => current + 1);

  return (
    <div id="top" className="min-h-screen bg-atmosphere text-text-primary">
      <DemoNavbar />

      <main
        id="main-content"
        className="mx-auto grid max-w-7xl grid-cols-1 items-start gap-6 px-3 pb-10 pt-5 sm:px-6 sm:pt-8 md:grid-cols-[minmax(0,1fr)_414px] md:gap-7 lg:min-h-[calc(100dvh-88px)] lg:grid-cols-[minmax(220px,1fr)_414px_minmax(220px,1fr)] lg:items-center lg:gap-8"
      >
        <section className="order-2 space-y-4 md:order-1 lg:sticky lg:top-28">
          {/* <div>
            <p className="font-mono text-[10px] font-semibold uppercase tracking-[0.12em] text-primary">
              FRESHLY · PREVIEW
            </p>
            <div className="mt-3 flex items-center gap-3">
              <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-control bg-primary text-white">
                <Leaf className="h-5 w-5" aria-hidden="true" />
              </span>
              <h1 className="font-display text-2xl font-extrabold leading-tight tracking-tight text-ink sm:text-3xl">
                Organize your pantry,
                <span className="block text-primary">then party.</span>
              </h1>
            </div>
            <p className="mt-3 max-w-md text-sm leading-relaxed text-text-secondary">
              Try Freshly in your browser. Explore your household inventory,
              expiry priorities, meal planner, and insights with sample data. no
              APK download or account needed.
            </p>
          </div>

          <section
            aria-labelledby="demo-controls-title"
            className="demo-card-pop rounded-card border border-white/80 bg-white/90 p-4 shadow-card sm:p-5"
          >
            <h2
              id="demo-controls-title"
              className="font-display text-base font-bold text-ink"
            >
              Explore the app
            </h2>
            <p className="mt-1 text-xs leading-relaxed text-text-secondary">
              Changes are saved only for this preview session.
            </p>
            <div className="mt-4 grid grid-cols-2 gap-2">
              <button
                type="button"
                onClick={openDashboard}
                disabled={previewStatus !== 'ready'}
                className="inline-flex min-h-11 items-center justify-center rounded-control bg-primary px-3 text-xs font-semibold text-white transition-colors hover:bg-primary-hover disabled:cursor-not-allowed disabled:opacity-50 motion-reduce:transition-none"
              >
                Open dashboard
              </button>
              <button
                type="button"
                onClick={resetPreview}
                disabled={previewStatus !== 'ready'}
                className="inline-flex min-h-11 items-center justify-center gap-1.5 rounded-control border border-border bg-white px-3 text-xs font-semibold text-text-primary transition-colors hover:bg-background disabled:cursor-not-allowed disabled:opacity-50 motion-reduce:transition-none"
              >
                <RotateCcw className="h-3.5 w-3.5" aria-hidden="true" />
                Reset demo
              </button>
            </div>
          </section>

          <p className="flex items-start gap-2 px-1 text-xs leading-relaxed text-text-secondary">
            Preview uses sample data. Camera and barcode scanning are
            unavailable in the browser.
          </p> */}
        </section>

        <DemoPhoneFrame
          frameRef={frameRef}
          frameKey={frameKey}
          status={previewStatus}
        />

        {/* <aside className="order-3 rounded-card border border-white/80 bg-white/90 p-4 shadow-card md:col-span-2 md:mx-auto md:w-full md:max-w-[740px] lg:col-span-1 lg:mx-0 lg:mt-3 lg:max-w-none">
          <div className="mb-4 flex items-center justify-between gap-3">
            <div>
              <p className="font-mono text-[10px] font-semibold uppercase tracking-[0.1em] text-primary">
                PREVIEW STATUS
              </p>
              <h2 className="mt-1 font-display text-base font-bold text-ink">
                Preview status
              </h2>
            </div>
            <span className="rounded-full bg-accent/25 px-2.5 py-1 font-mono text-[10px] font-bold uppercase tracking-wide text-ink">
              {previewStatus === 'ready'
                ? 'Ready'
                : previewStatus === 'checking'
                  ? 'Loading'
                  : 'Build required'}
            </span>
          </div>
          <dl className="grid grid-cols-[1fr_auto] gap-x-3 gap-y-3 text-xs">
            <dt className="text-text-secondary">Initial screen</dt>
            <dd className="font-semibold text-text-primary">
              {previewStatus === 'ready' ? 'Dashboard' : 'Unavailable'}
            </dd>
            <dt className="text-text-secondary">Data source</dt>
            <dd className="inline-flex items-center gap-1.5 font-semibold text-text-primary">
              <Database className="h-3.5 w-3.5 text-primary" aria-hidden="true" />
              Local fixtures
            </dd>
            <dt className="text-text-secondary">Backend connection</dt>
            <dd className="inline-flex items-center gap-1.5 font-semibold text-text-primary">
              <CheckCircle2 className="h-3.5 w-3.5 text-success" aria-hidden="true" />
              Not used
            </dd>
            <dt className="text-text-secondary">Camera &amp; scanning</dt>
            <dd className="font-semibold text-text-primary">Unavailable</dd>
          </dl>
        </aside> */}
      </main>
    </div>
  );
}
