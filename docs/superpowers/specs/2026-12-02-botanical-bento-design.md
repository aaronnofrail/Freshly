# Freshly Botanical Bento Design Specification

**Date:** 2026-12-02  
**Status:** Approved for Spec Review  
**Scope:** Canonical design docs (`docs/product/DESIGN.md`, `docs/product/DESIGN_TOKEN.md`), Next.js Web (`apps/web`), and Flutter Mobile (`apps/mobile`)

---

## 1. Design Direction & Goal

Freshly evolves from flat Swiss cards to a **Botanical Bento** visual system combining:
- **Estafet-inspired art style:** Luminous atmospheric gradient canvas, floating pill navigation bars, translucent frosted-glass cards with inset white data panels, high-contrast bento grid cards (white, frosted glass, warm highlight, and deep ink), pill CTAs with circular trailing `↗` icon badges, uppercase tracked mono eyebrow labels, and oversized tabular KPI numerals.
- **Freshly's Botanical Intelligence palette:** Deep forest green (`#174C3C`), muted sage (`#A8B8A0`), warm cream (`#F7F5EF`), deep botanical ink (`#1E2823`), and warm botanical amber (`#F2A65A`) for high-contrast highlight CTAs and spotlight bento cards.

This visual overhaul preserves 100% of Freshly's domain rules, API contracts, deterministic Expiry Intelligence boundaries, offline-first SQLite sync behavior, and WCAG 2.2 AA accessibility.

---

## 2. Canonical Color, Atmospheric & Surface Tokens

### 2.1 Core Brand & Text Colors
| Token | CSS Variable | Flutter Constant | Hex / Value | Usage |
|---|---|---|---|---|
| Primary | `--color-primary` | `FreshlyColors.primary` | `#174C3C` | Primary forest actions, active nav states, brand emblem |
| Primary Hover | `--color-primary-hover` | `FreshlyColors.primaryDark` | `#10372B` | Hover/pressed state for `#174C3C` controls |
| Secondary | `--color-secondary` | `FreshlyColors.secondary` | `#A8B8A0` | Soft botanical borders, muted tags, atmospheric accents |
| Accent / Highlight | `--color-accent` | `FreshlyColors.accent` | `#F2A65A` | High-contrast highlight CTAs (`↗` pill) and spotlight bento cards |
| Accent Hover | `--color-accent-hover` | `FreshlyColors.accentHover` | `#E69645` | Hover/pressed state for `#F2A65A` surfaces |
| Ink Surface | `--color-ink` | `FreshlyColors.ink` | `#1E2823` | Dark bento card surface, primary headings, pill arrow badge fill |
| Background Base | `--color-background` | `FreshlyColors.background` | `#F7F5EF` | Fallback solid background & muted neutral fill |
| Surface Solid | `--color-surface` | `FreshlyColors.surface` | `#FFFFFF` | Solid bento cards, floating pill navbars, inset panels, dialogs |
| Text Primary | `--color-text-primary` | `FreshlyColors.textPrimary` | `#1E2823` | Headings, KPI numerals, primary labels (and text on `#F2A65A`) |
| Text Secondary | `--color-text-secondary` | `FreshlyColors.textSecondary` | `#526058` | Descriptions and metadata (darkened slightly from `#68736C` to keep ≥4.5:1 contrast over frosted glass & gradient) |
| Border Subtle | `--color-border` | `FreshlyColors.border` | `#D5DDD6` | Standard 1px control & card borders |

### 2.2 Atmospheric Gradient & Glass Tokens
- **Atmospheric Canvas Gradient (`--bg-atmosphere` / `FreshlyGradients.atmosphere`):**
  - Web CSS: multi-stop soft botanical gradient combining luminous sage-mint glow at top/left (`#8FB298` / `#BFD5C3`) transitioning through soft eucalyptus mist (`#DFECE2`) into warm cream (`#F7F5EF`), overlaid with two subtle radial highlights (`rgba(242, 166, 90, 0.14)` warm sun/amber highlight and `rgba(23, 76, 60, 0.12)` deep botanical mist).
  - Flutter: `LinearGradient` (`Alignment.topLeft` → `Alignment.bottomRight`) from `Color(0xFF9AB8A2)` → `Color(0xFFCDE0D1)` → `Color(0xFFEAF2EC)` → `Color(0xFFF7F5EF)` rendered inside `FreshlyAtmosphericScaffold`, optionally layered with soft radial `DecoratedBox` glows.
- **Glass Bento Surface (`--surface-glass` / `FreshlyColors.glassSurface`):**
  - Fill: `rgba(255, 255, 255, 0.56)` (Web) / `Color(0x8FFFFFFF)` (Flutter) with `blur(18px)` backdrop filter where supported.
  - Border: `1px solid rgba(255, 255, 255, 0.62)`.
- **Inset White Sub-Panel (`--surface-inset`):**
  - `#FFFFFF` rounded `18px` panel nested inside a `glass` bento card (mirroring Estafet's `OWNER REVIEW` card with its nested `100%` white sub-card).
- **Dark Ink Bento Surface:**
  - `#1E2823` background, `#FFFFFF` display text, `#C7D3CA` secondary copy, `1px solid rgba(255, 255, 255, 0.12)` border.
- **Amber Highlight Bento Surface:**
  - `#F2A65A` background, `#1E2823` display text and eyebrows (high contrast ≥7:1), `1px solid rgba(30, 40, 35, 0.12)` border.

### 2.3 Radii, Elevation & Typography
- **Radius Scale:**
  - `--radius-pill`: `9999px` (floating navbars, CTA buttons, status badges, filter chips, dot containers)
  - `--radius-control-sm`: `10px` (compact chips, icon badges, small inline controls)
  - `--radius-control`: `14px` (form inputs, selects, textareas, compact inline controls)
  - `--radius-inset`: `18px` (nested inset white panels inside glass cards, modals)
  - `--radius-card`: `24px` (standard bento cards, floating sidebar)
  - `--radius-hero`: `28px` (landing showcase bento panels, main auth container)
- **Shadows:**
  - `--shadow-card`: `0 8px 30px rgba(23, 76, 60, 0.07)` (soft diffused botanical lift)
  - `--shadow-pill`: `0 10px 30px rgba(23, 76, 60, 0.12)` (floating pill navbar and floating bottom nav)
  - `--shadow-popover`: `0 16px 40px rgba(30, 40, 35, 0.16)`
- **Typography Roles (preserving `Manrope`, `Inter`, `IBM Plex Mono`):**
  - **Display Hero:** `Manrope` Bold/ExtraBold, `clamp(2rem, 4.5vw, 3.5rem)` (`32px–56px`), tracking `-0.03em`.
  - **KPI Display Numeral:** `Manrope` Bold, `36px–48px`, `tabular-nums`, tracking `-0.03em`, line-height `1.05`.
  - **Micro-Eyebrow:** `IBM Plex Mono` (or `Inter` Semibold), `11px–12px`, `uppercase`, letter-spacing `0.09em`.

---

## 3. Shared Component Contracts

### 3.1 Web Primitives (`apps/web/src/components/ui/`)
1. **`Card.tsx`**
   - Props: `variant?: 'solid' | 'glass' | 'highlight' | 'ink'` (default `'solid'`), `radius?: 'card' | 'hero' | 'inset'` (default `'card'`).
   - `CardHeader`, `CardTitle`, `CardDescription`, `CardContent` inherit surface-appropriate border and text colors automatically when inside `ink` or `highlight` cards (or via context/classes), so callers do not break.
2. **`Button.tsx`**
   - Shape: pill (`rounded-full`) across `sm`, `md`, `lg`.
   - Variants: `'primary'` (`#174C3C`), `'highlight'` (`#F2A65A` + `#1E2823` text), `'ink'` (`#1E2823` + `#FFFFFF` text), `'secondary'` (`#FFFFFF` + `#D5DDD6` border), `'ghost'`, `'destructive'`.
   - Optional `trailingArrow?: boolean` renders a circular `28px` `#1E2823` badge with white `ArrowUpRight` (`↗`) on `highlight`/`secondary`, or `#F2A65A` / `#FFFFFF` badge on `ink`/`primary` buttons.
3. **`BentoStat.tsx` (new small UI primitive)**
   - Exports `BentoEyebrow`, `BentoMetric`, and `DotMeter` (e.g., 5 circular dots filled proportionally for counts/completeness) so Landing, Dashboard, Planner, and Analytics share identical stat formatting.
4. **`StatusBadge.tsx`, `Field.tsx`, `Modal.tsx`, `StateFeedback.tsx`**
   - `StatusBadge`: Pill shape (`rounded-full`), keeping exact `data-status` attributes and WCAG labels/icons.
   - `Input` / `Select` / `Textarea`: `rounded-control` (`14px`), clean white fill with `#D5DDD6` border and `#174C3C` focus ring.
   - `Modal`: `rounded-hero` (`28px`), crisp white card with `shadow-popover`.

### 3.2 Flutter Primitives (`apps/mobile/lib/core/`)
1. **`freshly_tokens.dart` & `freshly_theme.dart`**
   - Add `FreshlyColors.ink`, `FreshlyColors.accentHover`, `FreshlyColors.glassSurface`, `FreshlyColors.glassBorder`, `FreshlyGradients.atmosphere`.
   - Update `FreshlyRadii` (`pill = 9999`, `control = 14`, `inset = 18`, `card = 24`, `hero = 28`).
   - Update `ThemeData` so `ElevatedButtonThemeData` and `OutlinedButtonThemeData` use `StadiumBorder()`, `InputDecorationTheme` uses `14px` corners, and `NavigationBarThemeData` supports the floating pill nav bar.
2. **`freshly_widgets.dart`**
   - `FreshlyAtmosphericScaffold`: Standard wrapper providing the full-bleed `FreshlyGradients.atmosphere` background, optional floating pill header/bottom nav slots, and safe-area handling.
   - `FreshlyCard`: Add `FreshlyCardVariant { solid, glass, highlight, ink }` and `borderRadius` override; `glass` uses `ClipRRect` + `BackdropFilter(ImageFilter.blur(sigmaX: 16, sigmaY: 16))` + translucent fill.
   - `FreshlyPillButton`: Stadium button supporting `primary`, `highlight`, `ink`, `secondary` styles and optional circular trailing `Icons.arrow_outward` badge.
   - `FreshlyEyebrow` & `FreshlyDotMeter`: Matching web micro-eyebrows and 5-dot visual indicators.

---

## 4. Navigation Shells & Screen Layouts

### 4.1 Web Public & Auth (`apps/web/src/app/page.tsx`, `AuthShell.tsx`, `login`, `register`, etc.)
- **Floating Pill Navbar:** Centered top container (`max-w-5xl`, `mt-5`), white pill (`rounded-full`, `bg-white/95`, `backdrop-blur-md`, `shadow-pill`, `px-3 py-2`) with:
  - Left: Freshly leaf emblem + `freshly.` wordmark.
  - Center: Uppercase tracked mono links (`HOME`, `CAPABILITIES`, `HOW IT WORKS`).
  - Right: `SIGN IN` link + warm amber pill `GET STARTED` button with circular dark `↗` icon badge.
- **Landing Hero & Bento Grid (`page.tsx`):**
  - Centered hero headline (`Manrope`, tight tracking), concise subtitle, and centered dual pill CTAs (`Sign In` in `#174C3C`/`#1E2823` pill, `Create Free Account ↗` in `#F2A65A` amber pill).
  - Asymmetric **3-Column Bento Showcase** below the hero:
    - Left (`glass` card, tall): `SCAN REVIEW` eyebrow + nested white inset panel showing `100%` (*"Every AI-extracted label stays a draft until confirmed by a household member."*).
    - Center (`solid` white card, tall): `EXPIRY SIGNALS` eyebrow + `5` oversized numeral + 5-dot indicator (*"Deterministic priority tiers & transparent shelf-life rules, never guessing when dates are missing."*).
    - Right (stacked 2 cards): Top `highlight` (`#F2A65A`) card (`OWNERSHIP & TRACKING` · `3` storage zones: Fridge, Freezer, Pantry) + Bottom `ink` (`#1E2823`) card (`OUR TARGET` · `Zero Surprise Spoilage` · `< 2 min` daily check-in).
  - Bottom `glass` band for How It Works (3 numbered steps) + `FoodSafetyDisclaimer`.
- **Auth Shell (`AuthShell.tsx`):** Floating pill topbar (`← Back to Freshly`), atmospheric gradient canvas, centered `28px` crisp white/glass bento card.

### 4.2 Web Authenticated Workspace (`apps/web/src/components/layout/AppShell.tsx` & `(app)/*`)
- **Canvas:** Persistent `bg-atmosphere` across `(app)` routes.
- **Desktop Sidebar:** Floating rounded card (`rounded-[24px]`, `m-4`, `bg-white/88 backdrop-blur-xl`, `border-white/70`, `shadow-card`) instead of a flush edge-to-edge sidebar. Active nav items become pill-shaped (`rounded-full bg-primary text-white`).
- **Mobile Header:** Floating pill top bar with `Freshly` mark, active household chip, and rounded drawer trigger.
- **Dashboard (`(app)/dashboard/page.tsx`):**
  - Top Bento KPI Row combining the 4 card tones:
    - `highlight` (`#F2A65A`) Urgent Attention count card (`URGENT ATTENTION` eyebrow + oversized count + `Review now ↗` link)
    - `solid` white Consume Soon count card (with `DotMeter`)
    - `glass` Frosted Active Inventory count card (with nested white quick-scan CTA inset)
    - `ink` (`#1E2823`) Planner Focus / Next Meal Action card
  - Below: Structured `solid` / `glass` bento cards for Attention List, Planner Recommendations, and Recent Additions.
- **Inner Routes (`inventory`, `scans`, `planner`, `analytics`, `households`, `notifications`, `settings`):**
  - Keep dense tables/forms on high-contrast `solid` white `24px` bento cards over the atmospheric gradient, with pill filter tabs, `BentoEyebrow` section headers, and pill primary/highlight CTAs.

### 4.3 Flutter Mobile (`apps/mobile/lib/features/**`)
- **Landing & Auth (`landing_screen.dart`, `login_screen.dart`, `register_screen.dart`, `forgot_password_screen.dart`, `reset_password_screen.dart`):**
  - Rendered inside `FreshlyAtmosphericScaffold`.
  - Top floating white pill header on `landing_screen.dart` (`freshly.` + compact `Sign in` pill).
  - Bento capability cards cycling `glass` (with inset white highlight), `solid`, `highlight` (`#F2A65A`), and `ink` (`#1E2823`), plus full-width `FreshlyPillButton` CTAs with trailing `↗` badge.
- **Authenticated Screens (`dashboard_screen.dart`, `inventory_*`, `scan_*`, `planner_screen.dart`, `analytics_screen.dart`, `notifications_screen.dart`, `households/*`):**
  - Wrapped in `FreshlyAtmosphericScaffold`.
  - `dashboard_screen.dart`: Asymmetric 2-column mobile bento KPI grid (amber Urgent card + ink Active card + frosted glass Scan inset card + white Consume Soon card with dot meter), followed by attention list and planner cards.
  - Provide a reusable `FreshlyFloatingNavBar` widget (floating white pill bottom bar with active `#174C3C` pill indicator) and wire screens cleanly so when the app shell/router is finalized, all tabs share the floating pill bar.

---

## 5. Verification & Constraints

- **Web Verification:**
  - `pnpm typecheck` / `tsc --noEmit`
  - `pnpm lint`
  - `pnpm test` (Vitest + Testing Library — update/extend existing component tests like `AppShell.test.tsx`, `InventoryForm.test.tsx`, etc., and add unit tests for new `Card` / `Button` variants without relaxing assertions)
  - `pnpm build`
- **Flutter Verification:**
  - Check if `flutter` / `dart` is available on the host; if absent (as noted in `.agent-workflow/TASK_BOARD.md`), perform strict static verification (imports, constructor signatures, widget tree consistency, zero deprecated Material 2 APIs) and report the exact verification scope without claiming runtime execution.
- **Documentation Governance:**
  - Update `docs/product/DESIGN.md` and `docs/product/DESIGN_TOKEN.md` alongside code changes so the canonical docs remain authoritative.
