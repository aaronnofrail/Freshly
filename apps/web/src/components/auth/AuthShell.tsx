'use client';

import React from 'react';
import Link from 'next/link';
import { Leaf } from 'lucide-react';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';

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
    <div className="flex min-h-screen flex-col justify-center bg-background px-4 py-10 sm:px-6">
      <div className="mx-auto w-full max-w-md space-y-6">
        <div className="flex flex-col items-center text-center">
          <Link href="/" className="inline-flex items-center gap-2.5">
            <span className="flex h-10 w-10 items-center justify-center rounded-control bg-primary text-white shadow-card">
              <Leaf className="h-5 w-5" aria-hidden="true" />
            </span>
            <span className="font-display text-2xl font-bold tracking-tight text-text-primary">
              Freshly
            </span>
          </Link>
          <p className="mt-1.5 text-xs font-medium uppercase tracking-wider text-text-secondary">
            Botanical Pantry Intelligence
          </p>
        </div>

        <main id="main-content">
          <Card>
            <CardHeader>
              <CardTitle className="text-xl">{title}</CardTitle>
              <CardDescription>{description}</CardDescription>
            </CardHeader>
            <CardContent className="space-y-5">{children}</CardContent>
          </Card>
        </main>

        {footer ? (
          <div className="text-center text-sm text-text-secondary">{footer}</div>
        ) : null}
      </div>
    </div>
  );
}
