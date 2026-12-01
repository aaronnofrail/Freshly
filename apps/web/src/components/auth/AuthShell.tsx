'use client';

import React from 'react';
import Link from 'next/link';
import { ArrowLeft, Leaf } from 'lucide-react';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';
import { BentoEyebrow } from '@/components/ui/BentoStat';

export function AuthShell({
  title,
  description,
  children,
  footer,
}: {
  title: string;
  description: string;
  children: React.ReactNode;
  footer?: React.ReactNode;
}) {
  return (
    <div className="flex min-h-screen flex-col bg-atmosphere px-4 py-5 text-text-primary sm:px-6">
      <header className="mx-auto w-full max-w-3xl">
        <div className="flex items-center justify-between rounded-full border border-white/80 bg-white/95 px-3 py-2 shadow-pill backdrop-blur-md sm:px-4">
          <Link href="/" className="flex items-center gap-2 pl-1">
            <span className="flex h-8 w-8 items-center justify-center rounded-full bg-primary text-white">
              <Leaf className="h-4 w-4" aria-hidden="true" />
            </span>
            <span className="font-display text-lg font-bold tracking-tight text-ink">
              freshly.
            </span>
          </Link>

          <Link
            href="/"
            className="inline-flex items-center gap-1.5 rounded-full border border-border bg-background/80 px-3.5 py-1.5 text-xs font-medium text-text-primary transition-colors hover:bg-background"
          >
            <ArrowLeft className="h-3.5 w-3.5" aria-hidden="true" />
            <span>Back to home</span>
          </Link>
        </div>
      </header>

      <div className="mx-auto flex w-full max-w-md flex-1 flex-col justify-center py-10">
        <main id="main-content" className="space-y-5">
          <Card variant="solid" radius="hero" className="bg-surface/95 backdrop-blur-md">
            <CardHeader className="px-6 pt-6">
              <BentoEyebrow className="text-primary">Botanical Pantry Intelligence</BentoEyebrow>
              <CardTitle className="mt-1.5 text-2xl font-bold">{title}</CardTitle>
              <CardDescription>{description}</CardDescription>
            </CardHeader>
            <CardContent className="space-y-5 px-6 pb-6">{children}</CardContent>
          </Card>

          {footer ? (
            <div className="rounded-full border border-white/60 bg-white/75 px-4 py-2.5 text-center text-sm text-text-secondary backdrop-blur-md">
              {footer}
            </div>
          ) : null}
        </main>
      </div>
    </div>
  );
}
