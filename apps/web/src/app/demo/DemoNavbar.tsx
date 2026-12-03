import Link from 'next/link';
import { ArrowUpRight, Leaf } from 'lucide-react';

export function DemoNavbar() {
  return (
    <header className="sticky top-0 z-30 pt-3 sm:pt-4">
      <div className="mx-auto max-w-7xl px-3 sm:px-6">
        <div className="flex items-center justify-between gap-2 rounded-full border border-white/80 bg-white/95 px-3 py-2 shadow-pill backdrop-blur-md sm:px-4">
          <Link
            href="/"
            className="flex min-h-11 shrink-0 items-center gap-2 pl-1"
          >
            <span className="flex h-8 w-8 items-center justify-center rounded-full bg-primary text-white">
              <Leaf className="h-4 w-4" aria-hidden="true" />
            </span>
            <span className="font-display text-lg font-bold tracking-tight text-ink">
              freshly.
            </span>
          </Link>

          <nav
            aria-label="Main navigation"
            className="hidden items-center gap-5 md:flex"
          >
            <Link
              href="/"
              className="font-mono text-[11px] font-semibold uppercase tracking-[0.08em] text-text-secondary transition-colors hover:text-primary"
            >
              HOME
            </Link>
            <Link
              href="/demo"
              aria-current="page"
              className="font-mono text-[11px] font-semibold uppercase tracking-[0.08em] text-primary"
            >
              APP PREVIEW
            </Link>
          </nav>

          <nav
            aria-label="Account navigation"
            className="flex shrink-0 items-center gap-1 sm:gap-2"
          >
            <Link
              href="/login"
              className="inline-flex min-h-11 items-center rounded-full px-3 text-xs font-semibold text-text-primary transition-colors hover:bg-background sm:px-4"
            >
              Sign in
            </Link>
            <Link
              href="/register"
              className="inline-flex min-h-11 items-center gap-1.5 rounded-full bg-accent px-3 text-xs font-semibold text-ink transition-colors hover:bg-accent-hover sm:px-4"
            >
              <span>Get started</span>
              <ArrowUpRight className="h-3.5 w-3.5" aria-hidden="true" />
            </Link>
          </nav>
        </div>
      </div>
    </header>
  );
}
