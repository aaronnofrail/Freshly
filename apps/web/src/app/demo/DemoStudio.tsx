'use client';

import React, { useEffect, useRef, useState } from 'react';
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

  return (
    <div id="top" className="min-h-screen bg-atmosphere text-text-primary">
      <DemoNavbar />

      <main
        id="main-content"
        className="mx-auto flex max-w-7xl justify-center px-3 pb-10 pt-5 sm:px-6 sm:pt-8 lg:min-h-[calc(100dvh-88px)] lg:items-center"
      >
        <DemoPhoneFrame
          frameRef={frameRef}
          frameKey={0}
          status={previewStatus}
        />
      </main>
    </div>
  );
}
