# Freshly Design System

> One Design System, Two Platform Experiences.

## 1. Design Direction

Freshly uses the **Botanical Bento** visual system, combining:

- **Botanical Intelligence Palette:** Deep forest green (`#174C3C`), muted sage (`#A8B8A0`), warm cream (`#F7F5EF`), deep botanical ink (`#1E2823`), and warm botanical amber (`#F2A65A`).
- **Botanical Bento Craft:** Luminous sage-to-cream atmospheric gradient canvas, floating pill navigation bars, translucent frosted-glass cards with inset white data panels, high-contrast bento card roles (`solid`, `glass`, `highlight`, and `ink`), pill CTAs with circular trailing `↗` icon badges, uppercase tracked mono eyebrow labels, and oversized tabular KPI numerals.

The interface should feel:

- Clear
- Functional
- Trustworthy
- Approachable
- Structured
- Consistent
- Luminous and tactile

The design prioritizes information clarity and calm scannability over decorative complexity.

## 2. Design Philosophy

### Clarity Over Decoration

Every visual element must serve a purpose.

Avoid unnecessary decorative elements that compete with
food information.

### Strong Information Hierarchy

Food names, quantities, dates, and priority information
must be easy to scan.

### Structured Layout

Use consistent alignment, deliberate spacing, and clear
content grouping across asymmetric and structured bento grids.

### Atmospheric Calm & Surface Contrast

Anchor pages on a soft sage-to-cream atmospheric gradient canvas
(`--bg-atmosphere` / `FreshlyGradients.atmosphere`) and separate
content through bento surface contrast (`solid`, `glass`,
`highlight`, `ink`), subtle `1px` borders, and soft diffused
botanical shadows rather than harsh drop shadows or visual clutter.

### Consistency Across Platforms

Web and mobile must share the same visual identity.

However, navigation, layout, and interaction patterns should
be adapted to each platform.

## 3. Color System

### Brand & Surface Colors

| Token | Hex / Value | Usage |
|---|---|---|
| Primary | `#174C3C` | Primary forest actions, active nav states, brand emblem |
| Primary Hover | `#10372B` | Hover and pressed state for `#174C3C` controls |
| Secondary | `#A8B8A0` | Supporting elements, soft botanical borders, muted tags |
| Accent / Highlight | `#F2A65A` | High-contrast highlight CTAs (`↗` pill) and spotlight bento cards |
| Accent Hover | `#E69645` | Hover and pressed state for `#F2A65A` surfaces |
| Ink | `#1E2823` | Dark bento card surface, primary headings, pill arrow badge fill |
| Background Base | `#F7F5EF` | Fallback solid background and muted neutral fill |
| Surface Solid | `#FFFFFF` | Solid bento cards, floating pill navbars, inset panels, dialogs |
| Glass Surface | `rgba(255, 255, 255, 0.56)` | Frosted bento card fill (`Color(0x8FFFFFFF)` on Flutter) with `blur(18px)` |
| Glass Border | `rgba(255, 255, 255, 0.62)` | Translucent frosted border (`Color(0x9EFFFFFF)` on Flutter) |

### Text & Border Colors

| Token | Hex | Usage |
|---|---|---|
| Text Primary | `#1E2823` | Headings, KPI numerals, primary labels, and text on `#F2A65A` |
| Text Secondary | `#526058` | Descriptions and metadata (maintains ≥4.5:1 contrast over glass & gradient) |
| Border | `#D5DDD6` | Standard `1px` dividers, form inputs, and solid card borders |

### Bento Surface Roles

| Variant | Fill | Text & Borders | Usage |
|---|---|---|---|
| `solid` | `#FFFFFF` | `#1E2823` primary, `#526058` secondary, `1px solid #D5DDD6` border | Dense tables, forms, standard KPI and inventory bento cards |
| `glass` | `rgba(255, 255, 255, 0.56)` + backdrop blur | `#1E2823` primary, `#526058` secondary, `1px solid rgba(255, 255, 255, 0.62)`; hosts `#FFFFFF` `18px` inset sub-panels | Featured scan/inventory summaries and showcase panels |
| `highlight` | `#F2A65A` | `#1E2823` display text & eyebrows (≥7:1 contrast), `1px solid rgba(30, 40, 35, 0.12)` | Urgent attention KPIs, storage highlights, primary spotlight CTAs |
| `ink` | `#1E2823` | `#FFFFFF` display text, `#C7D3CA` secondary copy, `1px solid rgba(255, 255, 255, 0.12)` | High-contrast target metrics, pending/unknown focus, dark anchor cards |

### Semantic Colors

| Token | Hex | Usage |
|---|---|---|
| Success | `#2F7D55` | Successful operations |
| Warning | `#D98B24` | Attention required |
| Error | `#C84C43` | Errors and critical states |
| Info | `#547B9A` | Informational messages |

Semantic colors must never be the only way to communicate
status or priority.

Always provide meaningful labels and context.

## 4. Typography

### Font Families

| Role | Typeface |
|---|---|
| Display | Manrope |
| Heading | Manrope |
| Body | Inter |
| UI Labels | Inter |
| Micro-Eyebrows & Technical Metadata | IBM Plex Mono |

### Font Weights & Special Roles

| Role | Weight & Treatment |
|---|---|
| Display Hero | `Manrope` Bold/ExtraBold, `clamp(2rem, 4.5vw, 3.5rem)` (`32px–56px`), tracking `-0.03em` |
| KPI Display Numeral | `Manrope` Bold, `36px–48px`, `tabular-nums`, tracking `-0.03em`, line-height `1.05` |
| Main Heading | `Manrope` Bold |
| Section Heading | `Manrope` Semibold |
| Body | `Inter` Regular |
| UI Label | `Inter` Medium |
| Important Label | `Inter` Semibold |
| Micro-Eyebrow | `IBM Plex Mono` (or `Inter` Semibold), `11px–12px`, `uppercase`, tracking `0.09em` for card category headers |
| Metadata | `IBM Plex Mono` Regular |

### Typography Principles

- Maintain a clear hierarchy.
- Avoid excessively small text.
- Food names must be visually prominent.
- Metadata must remain readable.
- Important information must not rely on typography
  weight alone.
- Use tabular numerals (`tabular-nums`) for KPI counts, dates, and statistics.

## 5. Spacing System

Use a consistent 4px-based spacing scale.

| Token | Value |
|---|---:|
| space-1 | 4px |
| space-2 | 8px |
| space-3 | 12px |
| space-4 | 16px |
| space-5 | 20px |
| space-6 | 24px |
| space-8 | 32px |
| space-10 | 40px |
| space-12 | 48px |
| space-16 | 64px |

Prefer existing spacing tokens over arbitrary values.

## 6. Border Radius

| Component | Token | Radius |
|---|---|---:|
| Floating Navbars, Pill CTAs, Status Badges, Filter Chips, Dot Containers | `pill` | `9999px` |
| Compact Chips, Icon Badges, Small Inline Controls | `control-sm` | `10px` |
| Form Inputs, Selects, Textareas | `control` | `14px` |
| Nested Inset White Sub-Panels Inside Glass Cards | `inset` | `18px` |
| Standard Bento Cards, Floating Workspace Sidebar | `card` | `24px` |
| Dialogs / Modals | `dialog` | `28px` |
| Showcase Hero Bento Panels, Auth Containers | `container` / `hero` | `28px` |

Use pill geometry (`9999px`) purposefully for floating navigation bars,
CTA buttons, status badges, and filter chips, paired with generous
`18px–28px` bento containers and structured `14px` form inputs.

## 7. Borders and Elevation

### Borders

- Default border width: `1px`.
- Use `#D5DDD6` on solid surfaces and `rgba(255, 255, 255, 0.62)` on glass surfaces.
- Use subtle borders to separate inset panels and reinforce layout structure without unnecessary outlines around every element.

### Shadows

- Card Lift (`--shadow-card`): `0 8px 30px rgba(23, 76, 60, 0.07)` — soft diffused botanical lift for bento cards and the floating workspace sidebar.
- Floating Pill (`--shadow-pill`): `0 10px 30px rgba(23, 76, 60, 0.12)` — floating pill topbars and bottom navigation bars.
- Popover & Modal (`--shadow-popover`): `0 16px 40px rgba(30, 40, 35, 0.16)` — dialogs, dropdowns, and elevated overlays.
- Use elevation to separate floating navigation and bento cards cleanly over the atmospheric gradient canvas.

## 8. Web Design Principles

The web application should use:

- The atmospheric sage-to-cream gradient canvas (`bg-atmosphere`) across public, auth, and authenticated routes.
- A centered floating pill topbar (`rounded-full`, `bg-white/95`, `backdrop-blur-md`, `shadow-pill`) on landing and auth views with uppercase mono links and pill CTAs (`↗` icon badge).
- A floating rounded workspace sidebar (`24px` radius, frosted white fill, `shadow-card`) with pill-shaped active nav items (`rounded-full bg-primary text-white`), paired with a floating pill workspace top bar.
- Clear page headers with micro-eyebrow labels (`IBM Plex Mono` uppercase).
- Multi-column asymmetric and structured bento grids where useful.
- High-contrast `solid` (`#FFFFFF`, `24px` radius) bento cards for dense tables, forms, and inventory lists.
- Responsive content containers and contextual pill actions near relevant content.

Desktop layouts should prioritize information density
without becoming visually crowded.

## 9. Mobile Design Principles

The mobile application should use:

- `FreshlyAtmosphericScaffold` providing the full-bleed `FreshlyGradients.atmosphere` backdrop and proper safe-area handling.
- A floating pill bottom navigation bar (`FreshlyFloatingNavBar`) with an active `#174C3C` pill indicator (`FreshlyRadii.pill`), plus floating white pill headers on landing and auth views.
- Single-column content paired with 2-column mobile bento KPI grids (`FreshlyCard` in `solid`, `glass`, `highlight`, and `ink` variants).
- Card-based inventory lists, `FreshlyEyebrow` headers, `FreshlyDotMeter` progress indicators, and `FreshlyPillButton` CTAs with optional trailing `↗` icon badges.
- Touch-friendly controls and quick camera access.
- Native platform interaction patterns and proper keyboard handling.

Avoid shrinking desktop layouts to fit mobile screens.

Design mobile layouts intentionally.

## 10. Inventory Visualization

Inventory information must follow this hierarchy:

1. Food name.
2. Quantity and unit.
3. Storage location.
4. Package date.
5. Estimated shelf-life.
6. Priority status.
7. Available actions.

Priority must include:
- A readable label.
- A meaningful explanation.
- Supporting visual indication.

Do not use color alone.

## 11. Date Visualization

The interface must distinguish:

### Package Date
A date printed on the original packaging and confirmed
or entered by the user.

### Estimated Shelf-Life
A system-generated estimate based on reference rules
and available storage context.

These values must never appear as if they are the same field.

## 12. Component States

Interactive components should support relevant states:

- Default
- Hover
- Focus
- Active
- Disabled
- Loading
- Error
- Success

Hover is primarily relevant to web.

Touch interaction must be considered on mobile.

## 13. Expiry Intelligence Visualization

Expiry Intelligence must communicate inventory priority
without presenting estimates as food safety guarantees.

### Priority States

| State | Meaning |
|---|---|
| Urgent Attention | Requires immediate attention |
| Consume Soon | Should be prioritized for consumption |
| Normal | No current priority indication |
| Unknown | Insufficient or unavailable information |

### Visualization Rules

- Always display a readable status label.
- Provide an explanation for the displayed status.
- Distinguish confirmed package dates from estimated shelf-life.
- Display the date basis used for evaluation.
- Show missing or conflicting information when relevant.
- Never interpret Unknown as Normal, safe, or expired.
- Never communicate food safety certainty through priority colors.

## 14. AI Scan Review

AI-assisted scanning must preserve user control.

### Scan Review Interface

The review interface should display:

- Recognized food name.
- Suggested category.
- Extracted package date.
- Suggested package date type.
- Suggested quantity and unit, when available.
- Information that could not be recognized.
- Editable fields.
- Confirmation and rejection actions.

### Interaction Rules

- AI results are candidates, not confirmed inventory records.
- Users must review and confirm before saving.
- Users can correct individual fields.
- Manual entry must remain available.
- Failed recognition must not block inventory creation.
- Do not present confidence values as guarantees of correctness.

## 15. Offline and Synchronization States

The Android application must clearly communicate local and server synchronization states.

### Required States

| State | Meaning |
|---|---|
| Online | Connected to the server |
| Offline | No current network connection |
| Pending Sync | Changes are waiting to synchronize |
| Syncing | Synchronization is in progress |
| Sync Conflict | Changes require resolution |
| Sync Failed | Synchronization could not complete |

### Visualization Rules

- Distinguish locally saved changes from server-confirmed changes.
- Show pending synchronization when relevant.
- Provide understandable conflict messages.
- Do not imply that a failed synchronization has been completed.
- Preserve locally queued operations until they are safely resolved.

## 16. Notification Design

Freshly supports in-app notifications and Android push notifications.

Notification categories include:

- Inventory attention.
- Expiry priority updates.
- Household invitations.
- Scan processing results.
- Household activity.
- Account and system information.

### Notification Principles

- Provide a clear title and concise explanation.
- Identify the related food item or household when applicable.
- Make relevant notifications actionable.
- Distinguish read and unread states.
- Avoid repetitive or unnecessary notifications.
- Do not communicate unsupported food safety claims.

## 17. Analytics Visualization

Analytics must support both personal and household perspectives.

### Supported Views

- Personal activity and contribution.
- Household inventory overview.
- Consumption history.
- Food waste records.
- Inventory utilization.
- Historical trends.

### Visualization Rules

- Provide clear labels, units, and date ranges.
- Distinguish missing data from zero values.
- Do not combine incompatible measurement units.
- Identify incomplete datasets.
- Compare equivalent time periods.
- Avoid presenting estimated improvements as verified outcomes.

Charts must prioritize readability and meaningful comparisons.

## 18. Planner Design

The MVP Planner focuses on helping users make consumption decisions using available inventory information.

### MVP Capabilities

- Display relevant inventory priorities.
- Present consumption suggestions.
- Allow users to review suggested actions.
- Require explicit confirmation before recording consumption.

### Deferred Capabilities

Full Recipe Planner functionality, including recipe catalogs,
custom recipes, and complete meal planning, is outside the MVP.

The interface must not imply that a suggested consumption action
automatically changes inventory quantities.

## 19. Component State Extensions

In addition to standard component states, components involved
in asynchronous or offline operations should support:

- Pending
- Processing
- Awaiting Review
- Synchronization Required
- Conflict
- Partial Data
- Unavailable

Use contextual explanations and recovery actions
where appropriate.

## 20. Iconography

- Use a consistent icon family and stroke style.
- Icons should support text labels.
- Avoid ambiguous icon-only actions.
- Maintain consistent icon sizing.
- Use icons to improve recognition, not decoration.

## 21. Imagery

Food imagery should:
- Be clear.
- Use consistent cropping.
- Support identification.
- Avoid unnecessary visual clutter.

Use image placeholders or explicit fallback states
when an image is unavailable.

## 22. Accessibility

- Maintain sufficient contrast.
- Provide visible focus indicators.
- Use readable font sizes.
- Support screen readers.
- Do not rely on color alone.
- Provide meaningful labels for controls.

Refer to ACCESSIBILITY.md for detailed requirements.

## 23. Design Consistency Rules

Before introducing a new style:

1. Check existing design tokens.
2. Check whether an existing component can be reused.
3. Follow the established visual hierarchy.
4. Avoid arbitrary colors and spacing.
5. Document intentional exceptions.

The design system is the single source of truth
for the Freshly interface.