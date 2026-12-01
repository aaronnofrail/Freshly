# Freshly Botanical Bento Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Align Freshly's canonical design docs, Next.js web app (`apps/web`), and Flutter mobile app (`apps/mobile`) with the **Botanical Bento** visual system (Estafet-inspired atmospheric gradient canvas, floating pill navbars, frosted glass + white + `#F2A65A` amber + `#1E2823` ink bento cards, pill CTAs with `↗` icon badges, uppercase mono eyebrows, and oversized tabular numerals).

**Architecture:** Upgrade the shared design contract in `docs/product/DESIGN.md` and `docs/product/DESIGN_TOKEN.md` first, then implement backward-compatible token and primitive upgrades (`Card`, `Button`, `BentoStat`, `StatusBadge`, `Field`, `Modal` on Web; `FreshlyColors`, `FreshlyGradients`, `FreshlyRadii`, `FreshlyAtmosphericScaffold`, `FreshlyCard`, `FreshlyPillButton`, `FreshlyEyebrow`, `FreshlyDotMeter`, `FreshlyFloatingNavBar` on Flutter), and finally update shells and feature screens across both platforms while keeping all domain logic, API hooks, offline SQLite sync, and WCAG 2.2 AA accessibility intact.

**Tech Stack:** Next.js 15 App Router, React 19, TypeScript 5.8, Tailwind CSS 3.4, Vitest 3 + Testing Library (`apps/web`); Flutter Material 3 + Riverpod + GoRouter (`apps/mobile`).

**Spec:** [2026-12-02-botanical-bento-design.md](file:///Users/dewipuspitasari/Coding/Projects/Freshly/docs/superpowers/specs/2026-12-02-botanical-bento-design.md)

## Global Constraints

- Preserve Freshly's Botanical Intelligence palette: Primary `#174C3C`, Primary Hover `#10372B`, Secondary `#A8B8A0`, Accent `#F2A65A`, Accent Hover `#E69645`, Ink `#1E2823`, Background `#F7F5EF`, Surface `#FFFFFF`, Text Primary `#1E2823`, Text Secondary `#526058`, Border `#D5DDD6`.
- Preserve all semantic colors (`#2F7D55` success, `#D98B24` warning, `#C84C43` error, `#547B9A` info) and never rely on color alone for status.
- Maintain WCAG 2.2 AA contrast (≥4.5:1 normal text, ≥3:1 large text) across `solid`, `glass`, `highlight` (`#F2A65A` with `#1E2823` text), and `ink` (`#1E2823` with `#FFFFFF` text) surfaces.
- Preserve all existing API endpoints, TanStack Query hooks, React Hook Form + Zod validation, `data-status` attributes, ARIA labels, and food-safety disclaimers.
- Verify Web with `pnpm --dir apps/web test`, `pnpm --dir apps/web typecheck`, `pnpm --dir apps/web lint`, and `pnpm --dir apps/web build`. Perform strict static verification for Flutter if `flutter` SDK is absent on host.

---

### Task 1: Update Canonical Design Docs (`DESIGN.md` & `DESIGN_TOKEN.md`)

**Files:**
- Modify: `docs/product/DESIGN.md:1-200`
- Modify: `docs/product/DESIGN_TOKEN.md:1-179`

**Interfaces:**
- Produces: Authoritative color, atmospheric gradient, glass, bento surface, pill radius, and typography tokens consumed by Task 2 (Web) and Task 5 (Flutter).

- [x] **Step 1: Update `docs/product/DESIGN.md` design direction, philosophy, surfaces, and radius rules**

Update Sections 1–7 of `docs/product/DESIGN.md` to replace "Restrained Visual Effects / avoid gradients" and "Do not make every element excessively rounded" with **Botanical Bento** rules:
- Visual direction: `Botanical Bento` combining Freshly's `Botanical Intelligence` color system with luminous sage-to-cream atmospheric gradients, frosted glass cards, crisp white/ink/amber bento contrast, pill navigation bars, and oversized tabular KPI typography.
- Surface roles: `solid` (`#FFFFFF`), `glass` (`rgba(255,255,255,0.56)` + blur + inset `#FFFFFF` sub-panels), `highlight` (`#F2A65A` + `#1E2823` text), `ink` (`#1E2823` + `#FFFFFF` text).
- Radius scale: `pill` (`9999px` for navbars, CTA buttons, badges, chips), `control-sm` (`10px`), `control` (`14px`), `inset` (`18px`), `card` (`24px`), `hero` (`28px`).
- Micro-eyebrow rule: uppercase tracked `IBM Plex Mono` (`11px–12px`, `0.09em` tracking) for card category headers.

- [x] **Step 2: Update `docs/product/DESIGN_TOKEN.md` CSS variables and Flutter token mapping**

Update `docs/product/DESIGN_TOKEN.md` Sections 1–6 to match:
```css
:root {
  --color-primary: #174C3C;
  --color-primary-hover: #10372B;
  --color-secondary: #A8B8A0;
  --color-accent: #F2A65A;
  --color-accent-hover: #E69645;
  --color-ink: #1E2823;

  --color-background: #F7F5EF;
  --color-surface: #FFFFFF;
  --color-surface-glass: rgba(255, 255, 255, 0.56);
  --color-border-glass: rgba(255, 255, 255, 0.62);

  --color-text-primary: #1E2823;
  --color-text-secondary: #526058;
  --color-border: #D5DDD6;

  --radius-pill: 9999px;
  --radius-control-sm: 10px;
  --radius-control: 14px;
  --radius-inset: 18px;
  --radius-card: 24px;
  --radius-dialog: 28px;
  --radius-container: 28px;

  --shadow-card: 0 8px 30px rgba(23, 76, 60, 0.07);
  --shadow-pill: 0 10px 30px rgba(23, 76, 60, 0.12);
  --shadow-popover: 0 16px 40px rgba(30, 40, 35, 0.16);
}
```
And document `FreshlyGradients.atmosphere`, `FreshlyColors.ink`, `FreshlyColors.glassSurface`, and `FreshlyRadii.pill/inset/hero` in Section 7.

- [x] **Step 3: Verify token consistency between `DESIGN.md`, `DESIGN_TOKEN.md`, and spec**

Run: `grep -nE "#174C3C|#F2A65A|#1E2823|#526058|#D5DDD6" docs/product/DESIGN.md docs/product/DESIGN_TOKEN.md`
Expected: Matching hex values across both files.

---

### Task 2: Upgrade Web Tokens (`globals.css` & `tailwind.config.ts`) and UI Primitives (`Card`, `Button`, `BentoStat`, `StatusBadge`, `Field`, `Modal`, `StateFeedback`)

**Files:**
- Modify: `apps/web/src/app/globals.css:1-110`
- Modify: `apps/web/tailwind.config.ts:1-58`
- Modify: `apps/web/src/components/ui/Card.tsx:1-67`
- Modify: `apps/web/src/components/ui/Button.tsx:1-68`
- Create: `apps/web/src/components/ui/BentoStat.tsx`
- Modify: `apps/web/src/components/ui/StatusBadge.tsx:63-87`
- Modify: `apps/web/src/components/ui/Field.tsx:43-94`
- Modify: `apps/web/src/components/ui/Modal.tsx:40-78`
- Modify: `apps/web/src/components/ui/StateFeedback.tsx:1-108`
- Test: `apps/web/src/components/ui/BentoPrimitives.test.tsx`

**Interfaces:**
- Produces:
  - Tailwind classes: `bg-atmosphere`, `bg-ink`, `bg-accent-hover`, `rounded-pill`, `rounded-inset`, `rounded-hero`, `shadow-pill`.
  - `Card` props: `variant?: 'solid' | 'glass' | 'highlight' | 'ink'`, `radius?: 'card' | 'hero' | 'inset'`
  - `Button` props: `variant?: 'primary' | 'secondary' | 'ghost' | 'destructive' | 'highlight' | 'ink'`, `trailingArrow?: boolean`
  - `BentoEyebrow`, `BentoMetric`, `DotMeter`, `BentoInset` from `@/components/ui/BentoStat`

- [x] **Step 1: Write failing unit tests for Web Bento primitives**

Create `apps/web/src/components/ui/BentoPrimitives.test.tsx`:
```tsx
import React from 'react';
import { render, screen } from '@testing-library/react';
import { describe, expect, it } from 'vitest';
import { Card, CardContent, CardTitle } from './Card';
import { Button } from './Button';
import { BentoEyebrow, BentoMetric, DotMeter } from './BentoStat';

describe('Botanical Bento UI primitives', () => {
  it('renders Card variants solid, glass, highlight, and ink with expected data attributes', () => {
    const { rerender } = render(
      <Card variant="glass" data-testid="bento-card">
        <CardContent>
          <CardTitle>Frosted</CardTitle>
        </CardContent>
      </Card>,
    );
    expect(screen.getByTestId('bento-card')).toHaveAttribute('data-variant', 'glass');

    rerender(
      <Card variant="highlight" data-testid="bento-card">
        <CardContent>Amber</CardContent>
      </Card>,
    );
    expect(screen.getByTestId('bento-card')).toHaveAttribute('data-variant', 'highlight');

    rerender(
      <Card variant="ink" data-testid="bento-card">
        <CardContent>Ink</CardContent>
      </Card>,
    );
    expect(screen.getByTestId('bento-card')).toHaveAttribute('data-variant', 'ink');
  });

  it('renders pill Button with highlight variant and circular trailing arrow badge', () => {
    render(
      <Button variant="highlight" trailingArrow>
        Get Started
      </Button>,
    );
    const btn = screen.getByRole('button', { name: 'Get Started' });
    expect(btn.className).toContain('rounded-full');
    expect(btn.querySelector('[data-trailing-arrow="true"]')).not.toBeNull();
  });

  it('renders BentoEyebrow, tabular BentoMetric, and DotMeter counts accurately', () => {
    render(
      <div>
        <BentoEyebrow>Expiry Signals</BentoEyebrow>
        <BentoMetric>5</BentoMetric>
        <DotMeter total={5} active={3} label="3 of 5 signals active" />
      </div>,
    );
    expect(screen.getByText('Expiry Signals').className).toContain('uppercase');
    expect(screen.getByText('5').className).toContain('tabular-nums');
    expect(screen.getByLabelText('3 of 5 signals active')).toBeInTheDocument();
  });
});
```

- [x] **Step 2: Run test to verify it fails**

Run: `pnpm --dir apps/web test src/components/ui/BentoPrimitives.test.tsx`
Expected: FAIL because `variant` on `Card`, `trailingArrow` on `Button`, and `./BentoStat` do not exist yet.

- [x] **Step 3: Update `globals.css` and `tailwind.config.ts` with Botanical Bento tokens & `.bg-atmosphere`**

In `apps/web/src/app/globals.css`:
- Add `--color-primary-hover: #10372B;`, `--color-accent-hover: #E69645;`, `--color-ink: #1E2823;`, `--color-surface-glass: rgba(255, 255, 255, 0.56);`, `--color-border-glass: rgba(255, 255, 255, 0.62);`, update `--color-text-secondary: #526058;`, `--color-border: #D5DDD6;`.
- Update radii (`--radius-pill: 9999px; --radius-control-sm: 10px; --radius-control: 14px; --radius-inset: 18px; --radius-card: 24px; --radius-dialog: 28px; --radius-container: 28px;`) and shadows (`--shadow-card`, `--shadow-pill`, `--shadow-popover`).
- Add `.bg-atmosphere` utility class:
```css
.bg-atmosphere {
  background-color: var(--color-background);
  background-image:
    radial-gradient(circle at 14% 12%, rgba(23, 76, 60, 0.14) 0%, transparent 46%),
    radial-gradient(circle at 86% 14%, rgba(242, 166, 90, 0.18) 0%, transparent 42%),
    radial-gradient(circle at 50% 62%, rgba(168, 184, 160, 0.28) 0%, transparent 60%),
    linear-gradient(155deg, #9db9a3 0%, #cfe0d2 28%, #eaf1eb 58%, #f7f5ef 100%);
  background-attachment: fixed;
}
```
In `apps/web/tailwind.config.ts`:
- Add `ink: 'var(--color-ink)'`, `'accent-hover': 'var(--color-accent-hover)'`, `'primary-hover': 'var(--color-primary-hover)'` to `colors`.
- Add `pill: 'var(--radius-pill)'`, `inset: 'var(--radius-inset)'`, `hero: 'var(--radius-container)'` to `borderRadius`.
- Add `pill: 'var(--shadow-pill)'` to `boxShadow`.

- [x] **Step 4: Implement `Card.tsx`, `Button.tsx`, and `BentoStat.tsx`**

Update `apps/web/src/components/ui/Card.tsx` to support `variant: 'solid' | 'glass' | 'highlight' | 'ink'` and `radius: 'card' | 'hero' | 'inset'` via React context (`CardVariantContext`) so `CardHeader`, `CardTitle`, and `CardDescription` adapt border/text colors automatically (e.g., white text in `ink`, `#1E2823` text in `highlight`, translucent white border in `ink`/`glass`). Set `data-variant={variant}` on the outer `div`.

Update `apps/web/src/components/ui/Button.tsx` to use `rounded-full`, add `'highlight'` (`bg-accent text-ink border border-accent hover:bg-accent-hover`) and `'ink'` (`bg-ink text-white border border-ink hover:bg-[#141b17]`), and add `trailingArrow?: boolean` rendering a `26px` circular badge (`data-trailing-arrow="true"`) containing `<ArrowUpRight className="h-3.5 w-3.5" aria-hidden="true" />`.

Create `apps/web/src/components/ui/BentoStat.tsx` exporting `BentoEyebrow`, `BentoMetric`, `BentoInset`, and `DotMeter`.

- [x] **Step 5: Update `StatusBadge.tsx`, `Field.tsx`, `Modal.tsx`, `StateFeedback.tsx` geometry**

- `StatusBadge.tsx`: change `rounded-control-sm` → `rounded-full` while keeping all `data-status` and `aria-label` attributes untouched.
- `Modal.tsx`: change `rounded-dialog` → `rounded-hero` and backdrop to `bg-ink/45 backdrop-blur-sm`.
- `StateFeedback.tsx`: update `LoadingSkeleton`, `EmptyState`, and `ErrorState` to `rounded-card` (`24px`) and `bg-surface/90 backdrop-blur`.

- [x] **Step 6: Run Web tests to verify Bento primitives + existing component tests pass**

Run: `pnpm --dir apps/web test`
Expected: PASS (12 test files, all tests passing).

---

### Task 3: Redesign Web Landing (`page.tsx`), Auth Shell (`AuthShell.tsx`), and App Workspace Shell (`AppShell.tsx`)

**Files:**
- Modify: `apps/web/src/app/page.tsx:1-177`
- Modify: `apps/web/src/components/auth/AuthShell.tsx:1-52`
- Modify: `apps/web/src/components/layout/AppShell.tsx:125-461`
- Modify: `apps/web/src/components/layout/AppShell.test.tsx:92-168`

**Interfaces:**
- Consumes: `Card` (`variant`, `radius`), `Button` (`variant`, `trailingArrow`), `BentoEyebrow`, `BentoMetric`, `BentoInset`, `DotMeter`, `.bg-atmosphere`.

- [x] **Step 1: Add layout regression assertions to `AppShell.test.tsx`**

Extend `apps/web/src/components/layout/AppShell.test.tsx` to assert that the workspace wrapper renders with the atmospheric canvas class (`bg-atmosphere`) and rounded floating sidebar/header structure while keeping all existing household/notification/logout assertions passing.

- [x] **Step 2: Run `AppShell.test.tsx` to verify new assertion fails before updating `AppShell.tsx`**

Run: `pnpm --dir apps/web test src/components/layout/AppShell.test.tsx`
Expected: FAIL on missing `bg-atmosphere`.

- [x] **Step 3: Redesign `apps/web/src/app/page.tsx` into Botanical Bento Showcase**

Implement Estafet's layout rhythm with Freshly's palette:
- Wrapper `<div className="min-h-screen bg-atmosphere text-text-primary">`
- Centered floating white pill navbar (`rounded-full bg-white/95 shadow-pill backdrop-blur-md px-3 py-2`) with `freshly.` logo mark, uppercase mono links (`HOME`, `CAPABILITIES`, `HOW IT WORKS`), `SIGN IN`, and amber pill `GET STARTED` CTA with circular `↗` icon badge.
- Centered hero headline, concise subcopy, and dual pill CTAs (`Sign In` in `ink`/`primary` pill, `Create Free Account` in `highlight` amber pill with `trailingArrow`).
- 3-column asymmetric Bento Grid:
  - Col 1 (`Card variant="glass" radius="hero"`): `SCAN REVIEW` eyebrow + `BentoInset` white card showing `100%` (*"Every AI-extracted label stays a draft until reviewed and confirmed by a household member."*).
  - Col 2 (`Card variant="solid" radius="hero"`): `EXPIRY INTELLIGENCE` eyebrow + `BentoMetric` `5` + `DotMeter` (`total={5} active={5}`) (*"Deterministic priority tiers from package dates, opened dates, and storage rules."*).
  - Col 3 (stacked 2 cards): Top `Card variant="highlight"` (`STORAGE ZONES` · `3` zones: Fridge, Freezer, Pantry) + Bottom `Card variant="ink"` (`OUR TARGET` · `Understand your pantry` · `< 2 min` daily check-in).
- 3-step How It Works bento strip + `FoodSafetyDisclaimer`.

- [x] **Step 4: Update `AuthShell.tsx` and `AppShell.tsx`**

- `AuthShell.tsx`: Wrap in `bg-atmosphere`, add floating white pill topbar (`freshly.` + `Back to home` pill link), and render auth form inside `Card variant="solid" radius="hero"` with subtle `backdrop-blur`.
- `AppShell.tsx`:
  - Root container uses `min-h-screen bg-atmosphere text-text-primary`.
  - Desktop sidebar (`lg:fixed lg:inset-y-4 lg:left-4 lg:w-64 lg:rounded-card lg:border lg:border-white/70 lg:bg-white/85 lg:backdrop-blur-xl lg:shadow-card`).
  - Active nav links use `rounded-full bg-primary text-white shadow-card`.
  - Top bar uses floating pill container (`mx-auto mt-3 max-w-7xl rounded-full border border-white/70 bg-white/85 px-4 shadow-pill backdrop-blur-xl`) with `HouseholdSwitcher`, pill `Scan Food`, amber/forest pill `Add Item`, and unread badge bell.

- [x] **Step 5: Run Web tests**

Run: `pnpm --dir apps/web test`
Expected: PASS (all Vitest suites including `AppShell.test.tsx`).

---

### Task 4: Update Web Inner Pages (`dashboard`, `inventory`, `scans`, `planner`, `analytics`, `households`, `notifications`, `settings`)

**Files:**
- Modify: `apps/web/src/app/(app)/dashboard/page.tsx:129-515`
- Modify: `apps/web/src/app/(app)/inventory/page.tsx`
- Modify: `apps/web/src/app/(app)/inventory/[id]/page.tsx`
- Modify: `apps/web/src/app/(app)/inventory/new/page.tsx`
- Modify: `apps/web/src/app/(app)/scans/page.tsx`
- Modify: `apps/web/src/app/(app)/scans/[id]/page.tsx`
- Modify: `apps/web/src/app/(app)/scan/page.tsx`
- Modify: `apps/web/src/app/(app)/planner/page.tsx`
- Modify: `apps/web/src/app/(app)/analytics/page.tsx`
- Modify: `apps/web/src/app/(app)/households/page.tsx`
- Modify: `apps/web/src/app/(app)/households/[id]/page.tsx`
- Modify: `apps/web/src/app/(app)/notifications/page.tsx`
- Modify: `apps/web/src/app/(app)/settings/page.tsx`

- [x] **Step 1: Upgrade Dashboard KPI & bento grid (`apps/web/src/app/(app)/dashboard/page.tsx`)**

Update the top KPI row to showcase the 4 Botanical Bento surface roles:
- Urgent Attention → `Card variant="highlight"` (`#F2A65A` + `#1E2823`) with `BentoEyebrow` + oversized `BentoMetric`
- Consume Soon → `Card variant="solid"` with `DotMeter` indicator
- Active Batches → `Card variant="glass"` with `BentoInset` white link panel (`Browse inventory ↗`)
- Unknown / Pending → `Card variant="ink"` (`#1E2823` + white numeral)
And upgrade section headers and quick action links to pill buttons + `BentoEyebrow` labels.

- [x] **Step 2: Align inner `(app)` pages with Botanical Bento surfaces and typography**

Apply `BentoEyebrow`, `BentoMetric`, pill action links/filters, and `Card` (`solid` / `glass`) variants consistently across `inventory`, `scans`, `planner`, `analytics`, `households`, `notifications`, and `settings` without modifying any API queries, form schemas, or test selectors.

- [x] **Step 3: Run full Web verification suite (`test`, `typecheck`, `lint`, `build`)**

Run: `pnpm --dir apps/web test && pnpm --dir apps/web typecheck && pnpm --dir apps/web lint && pnpm --dir apps/web build`
Expected: All 4 commands exit with code 0.

---

### Task 5: Upgrade Flutter Tokens, Theme & Shared Bento Widgets (`apps/mobile/lib/core/`)

**Files:**
- Modify: `apps/mobile/lib/core/theme/freshly_tokens.dart:1-317`
- Modify: `apps/mobile/lib/core/theme/freshly_theme.dart:1-360`
- Modify: `apps/mobile/lib/core/widgets/freshly_widgets.dart:1-585`

**Interfaces:**
- Produces:
  - `FreshlyColors.ink`, `FreshlyColors.accentHover`, `FreshlyColors.glassSurface`, `FreshlyColors.glassBorder`
  - `FreshlyGradients.atmosphere`
  - `FreshlyRadii.pill`, `FreshlyRadii.inset`, `FreshlyRadii.hero`, updated `card = 24`, `control = 14`
  - `FreshlyAtmosphericScaffold`, `FreshlyCardVariant`, `FreshlyPillButton`, `FreshlyEyebrow`, `FreshlyDotMeter`, `FreshlyFloatingNavBar`

- [ ] **Step 1: Update `freshly_tokens.dart`**

Add `ink = Color(0xFF1E2823)`, `accentHover = Color(0xFFE69645)`, `glassSurface = Color(0x8FFFFFFF)`, `glassBorder = Color(0x9EFFFFFF)`, update `textSecondary = Color(0xFF526058)` and `border = Color(0xFFD5DDD6)`, add `FreshlyGradients.atmosphere` (`LinearGradient` from `0xFF9AB8A2` → `0xFFCDE0D1` → `0xFFEAF2EC` → `0xFFF7F5EF`), and update `FreshlyRadii` (`pill = 9999.0`, `controlSm = 10.0`, `control = 14.0`, `inset = 18.0`, `card = 24.0`, `hero = 28.0`) and `FreshlyElevation` soft botanical shadows.

- [ ] **Step 2: Update `freshly_theme.dart`**

Configure `Scaffold` background transparent where wrapped by `FreshlyAtmosphericScaffold` (keeping fallback `FreshlyColors.background`), `ElevatedButtonThemeData` and `OutlinedButtonThemeData` with `StadiumBorder()`, `InputDecorationTheme` with `FreshlyRadii.controlRadius` (`14px`), and `AppBarTheme` transparent over atmospheric canvas.

- [ ] **Step 3: Upgrade `freshly_widgets.dart`**

- Add `FreshlyAtmosphericScaffold` rendering the `FreshlyGradients.atmosphere` backdrop + subtle warm amber & botanical radial glows behind `SafeArea` body + optional floating bottom nav.
- Update `FreshlyCard` to accept `FreshlyCardVariant variant = FreshlyCardVariant.solid` (`solid`, `glass`, `highlight`, `ink`) and `BorderRadius? borderRadius` (`glass` wraps child in `ClipRRect` + `BackdropFilter(filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16))`).
- Add `FreshlyPillButton` (supporting `primary`, `highlight`, `ink`, `secondary`, and `trailingArrow = true` circular `↗` icon badge), `FreshlyEyebrow`, `FreshlyDotMeter`, and `FreshlyFloatingNavBar`.
- Update `FreshlyStatusBadge` to `FreshlyRadii.pillRadius`.

---

### Task 6: Update Flutter Screens (`landing`, `auth`, `dashboard`, `inventory`, `scanner`, `planner`, `analytics`, `households`, `notifications`)

**Files:**
- Modify: `apps/mobile/lib/features/auth/landing_screen.dart`
- Modify: `apps/mobile/lib/features/auth/login_screen.dart`
- Modify: `apps/mobile/lib/features/auth/register_screen.dart`
- Modify: `apps/mobile/lib/features/auth/forgot_password_screen.dart`
- Modify: `apps/mobile/lib/features/auth/reset_password_screen.dart`
- Modify: `apps/mobile/lib/features/dashboard/dashboard_screen.dart`
- Modify: `apps/mobile/lib/features/inventory/inventory_list_screen.dart`
- Modify: `apps/mobile/lib/features/inventory/inventory_detail_screen.dart`
- Modify: `apps/mobile/lib/features/inventory/inventory_form_screen.dart`
- Modify: `apps/mobile/lib/features/scanner/scan_screen.dart`
- Modify: `apps/mobile/lib/features/scanner/scan_review_screen.dart`
- Modify: `apps/mobile/lib/features/planner/planner_screen.dart`
- Modify: `apps/mobile/lib/features/analytics/analytics_screen.dart`
- Modify: `apps/mobile/lib/features/notifications/notifications_screen.dart`
- Modify: `apps/mobile/lib/features/households/onboarding_screen.dart`
- Modify: `apps/mobile/lib/features/households/household_selector_screen.dart`
- Modify: `apps/mobile/lib/features/households/household_detail_screen.dart`

- [ ] **Step 1: Redesign `landing_screen.dart` and auth screens (`login`, `register`, `forgot_password`, `reset_password`)**

- `landing_screen.dart`: Use `FreshlyAtmosphericScaffold`, top floating white pill header (`freshly.` + `Sign in` pill), hero headline + dual `FreshlyPillButton` CTAs (`Create Account ↗` in `highlight` amber, `Sign In` in `ink`/`primary`), and 3 bento capability tiles (`glass` with nested white inset card, `solid` with `FreshlyDotMeter`, and `ink` target summary card).
- Auth screens: Wrap in `FreshlyAtmosphericScaffold`, floating pill back header, and crisp `28px` `FreshlyCard` form container.

- [ ] **Step 2: Redesign `dashboard_screen.dart` and remaining feature screens**

- `dashboard_screen.dart`: Wrap in `FreshlyAtmosphericScaffold`, pill-styled quick action chips, 2×2 mobile Bento KPI grid (`highlight` Urgent Attention, `solid` Consume Soon with dot meter, `glass` Active Inventory, `ink` Unknown/Pending), and bento attention/planner cards.
- Wrap `inventory_*`, `scan_*`, `planner_screen.dart`, `analytics_screen.dart`, `notifications_screen.dart`, and `households/*` in `FreshlyAtmosphericScaffold` with `FreshlyCard` bento containers, `FreshlyEyebrow` headers, and pill CTAs while preserving all Riverpod providers, offline sync banners, and camera/form interactions.

- [ ] **Step 3: Verify Flutter files**

Check if `flutter` is installed (`which flutter`); if available, run `flutter analyze` and `flutter test` in `apps/mobile`. If not installed, run static checks across `apps/mobile/lib` verifying balanced imports, widget constructor names, and zero references to removed tokens.

---

## Self-Review
1. **Spec coverage:** Every section of [2026-12-02-botanical-bento-design.md](file:///Users/dewipuspitasari/Coding/Projects/Freshly/docs/superpowers/specs/2026-12-02-botanical-bento-design.md) maps to a task: canonical docs (Task 1), Web tokens + primitives (Task 2), Web shells + landing (Task 3), Web inner pages (Task 4), Flutter tokens + primitives (Task 5), Flutter screens (Task 6).
2. **Placeholder check:** Exact hex tokens, radii, CSS classes, component prop types, test assertions, and commands are included.
3. **Type consistency:** `Card` (`variant`, `radius`), `Button` (`variant`, `trailingArrow`), `BentoEyebrow`/`BentoMetric`/`DotMeter`/`BentoInset`, and Flutter `FreshlyAtmosphericScaffold`/`FreshlyCardVariant`/`FreshlyPillButton`/`FreshlyEyebrow`/`FreshlyDotMeter`/`FreshlyFloatingNavBar` match across tasks and spec.
