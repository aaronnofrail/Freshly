'use client';

import React, { useEffect } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import {
  ArrowUpRight,
  BarChart3,
  CalendarCheck2,
  Camera,
  Leaf,
  Package,
  ShieldCheck,
} from 'lucide-react';
import { useAuth } from '@/lib/providers/AppProviders';
import { Card, CardContent } from '@/components/ui/Card';
import { BentoEyebrow, BentoInset, BentoMetric, DotMeter } from '@/components/ui/BentoStat';
import { FoodSafetyDisclaimer, LoadingSkeleton } from '@/components/ui/StateFeedback';

const HOW_IT_WORKS = [
  {
    step: '01 · RECORD',
    title: 'Add items manually or scan',
    description:
      'Camera access is never mandatory. Review every AI-extracted label detail before saving.',
  },
  {
    step: '02 · PRIORITIZE',
    title: 'Review transparent urgency',
    description:
      'See why each batch is Urgent Attention, Consume Soon, Normal, or Unknown.',
  },
  {
    step: '03 · CONSUME & LEARN',
    title: 'Log usage explicitly',
    description:
      'Record consumption or waste with one tap and inspect unit-separated household trends.',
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
      <div className="min-h-screen bg-atmosphere text-text-primary">
        <main id="main-content" className="mx-auto max-w-4xl px-4 py-16">
          <LoadingSkeleton rows={4} label="Loading Freshly" />
        </main>
      </div>
    );
  }

  return (
    <div id="top" className="min-h-screen bg-atmosphere text-text-primary">
      <header className="sticky top-0 z-30 pt-4 sm:pt-5">
        <div className="mx-auto max-w-5xl px-4 sm:px-6">
          <div className="flex items-center justify-between gap-3 rounded-full border border-white/80 bg-white/95 px-3 py-2 shadow-pill backdrop-blur-md sm:px-4">
            <Link href="/" className="flex items-center gap-2 pl-1">
              <span className="flex h-8 w-8 items-center justify-center rounded-full bg-primary text-white">
                <Leaf className="h-4 w-4" aria-hidden="true" />
              </span>
              <span className="font-display text-lg font-bold tracking-tight text-ink">
                freshly.
              </span>
            </Link>

            <nav
              aria-label="Primary landing navigation"
              className="hidden items-center gap-6 md:flex"
            >
              <a
                href="#top"
                className="font-mono text-[11px] font-semibold uppercase tracking-[0.09em] text-text-secondary transition-colors hover:text-primary"
              >
                HOME
              </a>
              <a
                href="#capabilities"
                className="font-mono text-[11px] font-semibold uppercase tracking-[0.09em] text-text-secondary transition-colors hover:text-primary"
              >
                CAPABILITIES
              </a>
              <a
                href="#how-it-works"
                className="font-mono text-[11px] font-semibold uppercase tracking-[0.09em] text-text-secondary transition-colors hover:text-primary"
              >
                HOW IT WORKS
              </a>
            </nav>

            <nav aria-label="Public navigation" className="flex items-center gap-2 sm:gap-3">
              <Link
                href="/login"
                className="rounded-full px-3 py-1.5 font-mono text-[11px] font-semibold uppercase tracking-[0.09em] text-text-primary transition-colors hover:bg-background"
              >
                SIGN IN
              </Link>
              <Link
                href="/register"
                className="inline-flex h-9 items-center gap-2 rounded-full border border-accent bg-accent pl-4 pr-1.5 font-mono text-[11px] font-semibold uppercase tracking-[0.08em] text-ink transition-colors hover:bg-accent-hover"
              >
                <span>GET STARTED</span>
                <span
                  aria-hidden="true"
                  className="inline-flex h-6 w-6 items-center justify-center rounded-full bg-ink text-white"
                >
                  <ArrowUpRight className="h-3.5 w-3.5" aria-hidden="true" />
                </span>
              </Link>
            </nav>
          </div>
        </div>
      </header>

      <main id="main-content" className="mx-auto max-w-6xl px-4 pb-16 pt-12 sm:px-6 sm:pt-16 lg:px-8">
        <section className="mx-auto max-w-3xl text-center">
          <span className="inline-flex items-center gap-1.5 rounded-full border border-white/75 bg-white/75 px-3.5 py-1.5 font-mono text-[11px] font-semibold uppercase tracking-[0.09em] text-primary shadow-card backdrop-blur-md">
            <ShieldCheck className="h-3.5 w-3.5" aria-hidden="true" />
            Calm, honest kitchen intelligence
          </span>
          <h1 className="mt-5 font-display text-4xl font-extrabold leading-[1.08] tracking-[-0.03em] text-ink sm:text-5xl lg:text-[3.5rem]">
            Know what is in your pantry and what needs attention today.
          </h1>
          <p className="mx-auto mt-5 max-w-2xl text-base leading-relaxed text-text-secondary sm:text-lg">
            Freshly helps households organize food inventory, keep printed package dates separate
            from estimated shelf-life rules, plan consumption before food spoils, and reduce
            preventable kitchen waste.
          </p>
          <div className="mt-8 flex flex-wrap items-center justify-center gap-3">
            <Link
              href="/login"
              className="inline-flex h-11 items-center justify-center rounded-full border border-ink bg-ink px-6 text-sm font-semibold text-white transition-colors hover:bg-[#141b17]"
            >
              Sign In
            </Link>
            <Link
              href="/register"
              className="inline-flex h-11 items-center gap-2 rounded-full border border-accent bg-accent pl-6 pr-2 text-sm font-semibold text-ink transition-colors hover:bg-accent-hover"
            >
              <span>Create Free Account</span>
              <span
                aria-hidden="true"
                className="inline-flex h-7 w-7 items-center justify-center rounded-full bg-ink text-white"
              >
                <ArrowUpRight className="h-4 w-4" aria-hidden="true" />
              </span>
            </Link>
          </div>
        </section>

        <section
          id="capabilities"
          aria-label="Freshly core capabilities"
          className="mt-12 grid grid-cols-1 gap-5 lg:grid-cols-3"
        >
          {/* Column 1: Frosted Glass Card with White Inset Panel */}
          <Card variant="glass" radius="hero" className="flex flex-col justify-between">
            <CardContent className="flex h-full flex-col justify-between p-6">
              <div>
                <div className="flex items-center justify-between gap-2">
                  <BentoEyebrow>SCAN REVIEW</BentoEyebrow>
                  <span className="inline-flex h-8 w-8 items-center justify-center rounded-full bg-white/80 text-primary">
                    <Camera className="h-4 w-4" aria-hidden="true" />
                  </span>
                </div>
                <h2 className="mt-3 font-display text-xl font-bold text-ink">
                  AI Package Scan with Review
                </h2>

                <BentoInset className="mt-5 space-y-2">
                  <BentoEyebrow className="text-primary">Draft Confirmation</BentoEyebrow>
                  <BentoMetric>100%</BentoMetric>
                  <p className="text-sm leading-relaxed text-text-secondary">
                    Every AI-extracted label stays a draft until reviewed and confirmed by a
                    household member.
                  </p>
                </BentoInset>
              </div>

              <p className="mt-5 text-xs font-medium text-text-secondary">
                Manual entry is always first-class — camera permissions are never required.
              </p>
            </CardContent>
          </Card>

          {/* Column 2: Crisp Solid White Card with Oversized KPI & DotMeter */}
          <Card variant="solid" radius="hero" className="flex flex-col justify-between">
            <CardContent className="flex h-full flex-col justify-between p-6">
              <div>
                <div className="flex items-center justify-between gap-2">
                  <BentoEyebrow>EXPIRY INTELLIGENCE</BentoEyebrow>
                  <span className="inline-flex h-8 w-8 items-center justify-center rounded-full bg-background text-primary">
                    <CalendarCheck2 className="h-4 w-4" aria-hidden="true" />
                  </span>
                </div>

                <div className="mt-5">
                  <BentoMetric>5</BentoMetric>
                  <div className="mt-3 flex items-center gap-3">
                    <DotMeter
                      total={5}
                      active={5}
                      label="5 deterministic priority signals active"
                    />
                    <span className="font-mono text-[11px] font-medium uppercase tracking-[0.06em] text-text-secondary">
                      Priority rules
                    </span>
                  </div>
                </div>

                <h2 className="mt-5 font-display text-xl font-bold text-ink">
                  Deterministic Priority Tiers
                </h2>
                <p className="mt-2 text-sm leading-relaxed text-text-secondary">
                  Prioritizes batches transparently from printed package dates, opened dates, and
                  storage rules—never guessing when data is missing.
                </p>
              </div>

              <div className="mt-5 flex flex-wrap gap-1.5">
                {['Urgent Attention', 'Consume Soon', 'Normal', 'Unknown'].map((tier) => (
                  <span
                    key={tier}
                    className="rounded-full border border-border bg-background px-2.5 py-1 text-[11px] font-medium text-text-primary"
                  >
                    {tier}
                  </span>
                ))}
              </div>
            </CardContent>
          </Card>

          {/* Column 3: Stacked Highlight Amber + Deep Ink Bento Cards */}
          <div className="flex flex-col gap-5">
            <Card variant="highlight" radius="hero">
              <CardContent className="p-6">
                <div className="flex items-center justify-between gap-2">
                  <BentoEyebrow>OWNERSHIP &amp; TRACKING</BentoEyebrow>
                  <span className="inline-flex h-8 w-8 items-center justify-center rounded-full bg-ink/10 text-ink">
                    <Package className="h-4 w-4" aria-hidden="true" />
                  </span>
                </div>
                <div className="mt-4 flex items-baseline gap-3">
                  <BentoMetric>3</BentoMetric>
                  <span className="font-display text-base font-bold text-ink">Storage Zones</span>
                </div>
                <p className="mt-2 text-sm leading-relaxed text-ink/85">
                  Organize Fridge, Freezer, and Pantry batches per household with immutable usage
                  and waste logs.
                </p>
              </CardContent>
            </Card>

            <Card variant="ink" radius="hero" className="flex-1">
              <CardContent className="flex h-full flex-col justify-between p-6">
                <div>
                  <div className="flex items-center justify-between gap-2">
                    <BentoEyebrow>OUR TARGET</BentoEyebrow>
                    <span className="inline-flex h-8 w-8 items-center justify-center rounded-full bg-white/10 text-accent">
                      <BarChart3 className="h-4 w-4" aria-hidden="true" />
                    </span>
                  </div>
                  <BentoMetric className="mt-4">&lt; 2 min</BentoMetric>
                  <h2 className="mt-2 font-display text-lg font-bold text-white">
                    Zero Surprise Spoilage
                  </h2>
                </div>
                <p className="mt-2 text-sm leading-relaxed text-[#C7D3CA]">
                  Daily pantry check-in with consumption &amp; waste analytics separated strictly by
                  measurement unit.
                </p>
              </CardContent>
            </Card>
          </div>
        </section>

        <section id="how-it-works" className="mt-10">
          <Card variant="glass" radius="hero">
            <CardContent className="p-6 sm:p-8">
              <div className="flex flex-col justify-between gap-2 sm:flex-row sm:items-end">
                <div>
                  <BentoEyebrow>HOW FRESHLY WORKS</BentoEyebrow>
                  <h2 className="mt-1.5 font-display text-2xl font-bold tracking-tight text-ink">
                    Three calm steps from purchase to plate
                  </h2>
                </div>
                <Link
                  href="/register"
                  className="inline-flex items-center gap-1.5 font-mono text-[11px] font-semibold uppercase tracking-[0.09em] text-primary hover:underline"
                >
                  <span>Start your household</span>
                  <ArrowUpRight className="h-3.5 w-3.5" aria-hidden="true" />
                </Link>
              </div>

              <ol className="mt-6 grid grid-cols-1 gap-4 sm:grid-cols-3">
                {HOW_IT_WORKS.map((item) => (
                  <li key={item.step}>
                    <BentoInset className="h-full">
                      <span className="font-mono text-[11px] font-semibold uppercase tracking-[0.09em] text-primary">
                        {item.step}
                      </span>
                      <p className="mt-2 font-display text-base font-bold text-ink">{item.title}</p>
                      <p className="mt-1 text-xs leading-relaxed text-text-secondary">
                        {item.description}
                      </p>
                    </BentoInset>
                  </li>
                ))}
              </ol>
            </CardContent>
          </Card>
        </section>

        <div className="mt-8">
          <FoodSafetyDisclaimer />
        </div>
      </main>
    </div>
  );
}
