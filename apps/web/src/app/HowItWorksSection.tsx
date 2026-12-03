import Link from 'next/link';
import { ArrowUpRight } from 'lucide-react';

const HOW_IT_WORKS = [
  {
    step: '1',
    label: 'RECORD',
    title: 'Add items manually or scan',
    description:
      'Camera access is never mandatory. Review every AI-extracted label detail before saving.',
    badge: 'bg-primary text-white',
  },
  {
    step: '2',
    label: 'PRIORITIZE',
    title: 'Review transparent urgency',
    description:
      'See why each batch is Urgent Attention, Consume Soon, Normal, or Unknown.',
    badge: 'bg-primary text-white',
  },
  {
    step: '3',
    label: 'CONSUME & LEARN',
    title: 'Log usage explicitly',
    description:
      'Record consumption or waste with one tap and inspect unit-separated household trends.',
    badge: 'bg-secondary text-ink',
  },
  {
    step: '4',
    label: 'EXPLORE',
    title: 'Try Freshly with sample data',
    description:
      'Open the interactive app preview with local household data—no sign-in required.',
    badge: 'bg-accent text-ink',
    href: '/demo',
    cta: 'Try the demo',
  },
] as const;

export function HowItWorksSection() {
  return (
    <section
      id="how-it-works"
      aria-labelledby="how-it-works-title"
      className="mt-14 scroll-mt-28"
    >
      <div className="flex flex-col justify-between gap-5 md:flex-row md:items-end">
        <div>
          <p className="inline-flex items-center gap-2 font-mono text-[11px] font-semibold uppercase tracking-[0.09em] text-primary">
            HOW IT WORKS
          </p>
          <h2
            id="how-it-works-title"
            className="mt-4 max-w-3xl font-display text-3xl font-extrabold leading-tight tracking-[-0.03em] text-ink sm:text-4xl lg:text-5xl"
          >
            A calmer pantry in four simple steps.
          </h2>
        </div>
        <Link
          href="/register"
          className="inline-flex min-h-11 items-center gap-1.5 self-start font-mono text-[11px] font-semibold uppercase tracking-[0.09em] text-primary hover:underline md:self-auto"
        >
          <span>Start your household</span>
          <ArrowUpRight className="h-3.5 w-3.5" aria-hidden="true" />
        </Link>
      </div>

      <ol
        aria-label="Freshly workflow"
        className="mt-8 grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4"
      >
        {HOW_IT_WORKS.map((item) => (
          <li key={item.step} className="h-full">
            <article className="flex h-full flex-col rounded-card border border-white/80 bg-white/90 p-5 shadow-card sm:p-6">
              <span
                aria-hidden="true"
                className={`flex h-14 w-14 items-center justify-center rounded-full font-display text-lg font-bold ${item.badge}`}
              >
                {item.step}
              </span>
              <div className="mt-8">
                <p className="font-mono text-[11px] font-semibold uppercase tracking-[0.09em] text-text-primary">
                  {item.label}
                </p>
                <h3 className="mt-2 font-display text-lg font-bold leading-snug text-ink">
                  {item.title}
                </h3>
                <p className="mt-2 text-sm leading-relaxed text-text-secondary">
                  {item.description}
                </p>
              </div>
              {'cta' in item && (
                <Link
                  href={item.href}
                  className="mt-auto inline-flex min-h-11 items-center gap-2 pt-6 font-mono text-[11px] font-semibold uppercase tracking-[0.08em] text-primary hover:underline"
                >
                  <span>{item.cta}</span>
                  <ArrowUpRight className="h-3.5 w-3.5" aria-hidden="true" />
                </Link>
              )}
            </article>
          </li>
        ))}
      </ol>
    </section>
  );
}
