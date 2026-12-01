'use client';

import React, { useEffect } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { ArrowRight, BarChart3, Camera, CalendarCheck2, Leaf, Package, ShieldCheck } from 'lucide-react';
import { useAuth } from '@/lib/providers/AppProviders';
import { Card, CardContent } from '@/components/ui/Card';
import { FoodSafetyDisclaimer, LoadingSkeleton } from '@/components/ui/StateFeedback';

const CAPABILITIES = [
  {
    title: 'Household-Scoped Pantry',
    description:
      'Track food batches, quantities, storage locations, and immutable consumption or waste history per household.',
    Icon: Package,
  },
  {
    title: 'AI Package Scan with Review',
    description:
      'Snap or upload package labels to extract candidate names and dates. Every result stays a draft until you confirm.',
    Icon: Camera,
  },
  {
    title: 'Deterministic Expiry Intelligence',
    description:
      'Prioritizes items transparently from printed package dates, opened dates, and storage rules—never guessing when data is missing.',
    Icon: CalendarCheck2,
  },
  {
    title: 'Waste & Consumption Analytics',
    description:
      'Inspect household consumption and discard patterns separated strictly by measurement unit with data completeness notices.',
    Icon: BarChart3,
  },
];

export default function LandingPage() {
  const router = useRouter();
  const { isAuthenticated, isLoading } = useAuth();

  useEffect(() => {
    if (!isLoading && isAuthenticated) {
      router.replace('/dashboard');
    }
  }, [isLoading, isAuthenticated, router]);

  if (isLoading || isAuthenticated) {
    return (
      <main id="main-content" className="mx-auto max-w-4xl px-4 py-16">
        <LoadingSkeleton rows={4} label="Loading Freshly" />
      </main>
    );
  }

  return (
    <div className="min-h-screen bg-background text-text-primary">
      <header className="border-b border-border bg-surface/95 backdrop-blur">
        <div className="mx-auto flex h-16 max-w-6xl items-center justify-between px-4 sm:px-6 lg:px-8">
          <Link href="/" className="flex items-center gap-2.5">
            <span className="flex h-9 w-9 items-center justify-center rounded-control-sm bg-primary text-white">
              <Leaf className="h-5 w-5" aria-hidden="true" />
            </span>
            <div>
              <span className="font-display text-lg font-bold tracking-tight text-text-primary">
                Freshly
              </span>
              <span className="hidden text-xs text-text-secondary sm:block">
                Botanical Pantry Intelligence
              </span>
            </div>
          </Link>

          <nav aria-label="Public navigation" className="flex items-center gap-2.5">
            <Link
              href="/login"
              className="inline-flex h-9 items-center justify-center rounded-control border border-border bg-surface px-4 text-sm font-medium text-text-primary transition-colors hover:bg-background"
            >
              Sign in
            </Link>
            <Link
              href="/register"
              className="inline-flex h-9 items-center justify-center rounded-control bg-primary px-4 text-sm font-medium text-white transition-colors hover:bg-[#123d30]"
            >
              Get started
            </Link>
          </nav>
        </div>
      </header>

      <main id="main-content" className="mx-auto max-w-6xl px-4 py-12 sm:px-6 lg:px-8">
        <section className="rounded-container border border-border bg-surface p-8 shadow-card sm:p-12">
          <div className="max-w-3xl space-y-5">
            <span className="inline-flex items-center gap-1.5 rounded-full border border-secondary bg-background px-3 py-1 text-xs font-semibold text-primary">
              <ShieldCheck className="h-3.5 w-3.5" aria-hidden="true" />
              Calm, honest kitchen intelligence
            </span>
            <h1 className="font-display text-3xl font-extrabold tracking-tight text-text-primary sm:text-5xl">
              Know what is in your pantry and what needs attention today.
            </h1>
            <p className="text-base leading-relaxed text-text-secondary sm:text-lg">
              Freshly helps households organize food inventory, keep printed package dates separate
              from estimated shelf-life rules, plan consumption before food spoils, and reduce
              preventable kitchen waste.
            </p>
            <div className="flex flex-wrap gap-3 pt-2">
              <Link
                href="/register"
                className="inline-flex h-11 items-center gap-2 rounded-control bg-primary px-5 text-sm font-semibold text-white transition-colors hover:bg-[#123d30]"
              >
                <span>Create free account</span>
                <ArrowRight className="h-4 w-4" aria-hidden="true" />
              </Link>
              <Link
                href="/login"
                className="inline-flex h-11 items-center rounded-control border border-border bg-surface px-5 text-sm font-semibold text-text-primary transition-colors hover:bg-background"
              >
                Sign in to existing household
              </Link>
            </div>
          </div>
        </section>

        <section className="mt-10 grid grid-cols-1 gap-5 sm:grid-cols-2">
          {CAPABILITIES.map(({ title, description, Icon }) => (
            <Card key={title}>
              <CardContent className="flex items-start gap-4 p-6">
                <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-control bg-background text-primary">
                  <Icon className="h-5 w-5" aria-hidden="true" />
                </span>
                <div>
                  <h2 className="font-display text-base font-bold text-text-primary">{title}</h2>
                  <p className="mt-1.5 text-sm leading-relaxed text-text-secondary">
                    {description}
                  </p>
                </div>
              </CardContent>
            </Card>
          ))}
        </section>

        <section className="mt-10 rounded-card border border-border bg-surface p-6 shadow-card">
          <h2 className="font-display text-lg font-bold text-text-primary">
            How Freshly works
          </h2>
          <ol className="mt-4 grid grid-cols-1 gap-4 text-sm sm:grid-cols-3">
            <li className="rounded-control border border-border bg-background p-4">
              <span className="font-mono text-xs font-semibold text-primary">01 · RECORD</span>
              <p className="mt-1 font-semibold text-text-primary">Add items manually or scan</p>
              <p className="mt-1 text-xs text-text-secondary">
                Camera access is never mandatory. Review every AI-extracted detail before saving.
              </p>
            </li>
            <li className="rounded-control border border-border bg-background p-4">
              <span className="font-mono text-xs font-semibold text-primary">02 · PRIORITIZE</span>
              <p className="mt-1 font-semibold text-text-primary">Review transparent urgency</p>
              <p className="mt-1 text-xs text-text-secondary">
                See why each item is Urgent Attention, Consume Soon, Normal, or Unknown.
              </p>
            </li>
            <li className="rounded-control border border-border bg-background p-4">
              <span className="font-mono text-xs font-semibold text-primary">03 · CONSUME & LEARN</span>
              <p className="mt-1 font-semibold text-text-primary">Log usage explicitly</p>
              <p className="mt-1 text-xs text-text-secondary">
                Record consumption or waste with a single tap and review household trends.
              </p>
            </li>
          </ol>
        </section>

        <div className="mt-8">
          <FoodSafetyDisclaimer />
        </div>
      </main>
    </div>
  );
}
