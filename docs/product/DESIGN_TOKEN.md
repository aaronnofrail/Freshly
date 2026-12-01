# Design Tokens — Freshly

This document defines the shared **Botanical Bento** design-token contract
for the web and mobile applications.

Web and Flutter implementations may use different
technical structures, but token values and meanings
must remain consistent.

## 1. Color Tokens

### Brand & Ink

| Token | Value | Usage |
|---|---|---|
| primary | `#174C3C` | Primary forest actions, active nav states, brand emblem |
| primary-hover | `#10372B` | Hover/pressed state for `#174C3C` controls |
| secondary | `#A8B8A0` | Soft botanical borders, muted tags, atmospheric accents |
| accent | `#F2A65A` | High-contrast highlight CTAs (`↗` pill) and spotlight bento cards |
| accent-hover | `#E69645` | Hover/pressed state for `#F2A65A` surfaces |
| ink | `#1E2823` | Dark bento card surface, primary headings, pill arrow badge fill |

### Surfaces & Borders

| Token | Value | Usage |
|---|---|---|
| background | `#F7F5EF` | Fallback solid background & muted neutral fill |
| surface | `#FFFFFF` | Solid bento cards, floating pill navbars, inset panels, dialogs |
| surface-glass | `rgba(255, 255, 255, 0.56)` | Frosted bento card fill (`Color(0x8FFFFFFF)` on Flutter) with `blur(18px)` |
| border-glass | `rgba(255, 255, 255, 0.62)` | Frosted bento card border (`Color(0x9EFFFFFF)` on Flutter) |
| border | `#D5DDD6` | Standard `1px` control, divider, and solid card borders |

### Bento Surface Roles

| Variant | Background | Foreground | Border |
|---|---|---|---|
| `solid` | `#FFFFFF` | `#1E2823` primary, `#526058` secondary | `1px solid #D5DDD6` |
| `glass` | `rgba(255, 255, 255, 0.56)` + backdrop blur | `#1E2823` primary, `#526058` secondary (hosts `#FFFFFF` `18px` inset sub-panels) | `1px solid rgba(255, 255, 255, 0.62)` |
| `highlight` | `#F2A65A` | `#1E2823` display text & eyebrows | `1px solid rgba(30, 40, 35, 0.12)` |
| `ink` | `#1E2823` | `#FFFFFF` display text, `#C7D3CA` secondary copy | `1px solid rgba(255, 255, 255, 0.12)` |

### Text

| Token | Value | Usage |
|---|---|---|
| text-primary | `#1E2823` | Headings, KPI numerals, primary labels, and text on `#F2A65A` |
| text-secondary | `#526058` | Descriptions and metadata (≥4.5:1 contrast over glass & gradient) |

### Semantic

| Token | Value |
|---|---|
| success | `#2F7D55` |
| warning | `#D98B24` |
| error | `#C84C43` |
| info | `#547B9A` |

## 2. CSS Variables & Atmospheric Canvas

The following variables should be used as the
web application's shared token source.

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

  --color-success: #2F7D55;
  --color-warning: #D98B24;
  --color-error: #C84C43;
  --color-info: #547B9A;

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

### Atmospheric Canvas (`.bg-atmosphere`)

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

## 3. Typography Tokens

### Font Families

```css
:root {
  --font-display: "Manrope", sans-serif;
  --font-body: "Inter", sans-serif;
  --font-mono: "IBM Plex Mono", monospace;
}
```

### Semantic Mapping & Special Roles

| Role | Font | Treatment |
|---|---|---|
| Display Hero | Manrope | Bold/ExtraBold, `clamp(2rem, 4.5vw, 3.5rem)` (`32px–56px`), tracking `-0.03em` |
| KPI Display Numeral | Manrope | Bold, `36px–48px`, `tabular-nums`, tracking `-0.03em`, line-height `1.05` |
| H1–H3 | Manrope | Bold / Semibold |
| Body | Inter | Regular |
| Button | Inter | Medium / Semibold |
| Input | Inter | Regular |
| Micro-Eyebrow | IBM Plex Mono (or Inter Semibold) | `11px–12px`, `uppercase`, letter-spacing `0.09em` |
| Metadata | IBM Plex Mono | Regular |

## 4. Spacing Tokens

```css
:root {
  --space-1: 4px;
  --space-2: 8px;
  --space-3: 12px;
  --space-4: 16px;
  --space-5: 20px;
  --space-6: 24px;
  --space-8: 32px;
  --space-10: 40px;
  --space-12: 48px;
  --space-16: 64px;
}
```

## 5. Radius Tokens

```css
:root {
  --radius-pill: 9999px;
  --radius-control-sm: 10px;
  --radius-control: 14px;
  --radius-inset: 18px;
  --radius-card: 24px;
  --radius-dialog: 28px;
  --radius-container: 28px;
}
```

On Tailwind (`apps/web/tailwind.config.ts`) and Flutter (`FreshlyRadii`), `--radius-container` (`28px`) is also exposed as `hero` for showcase bento panels and auth containers.

## 6. Border and Shadow Tokens

```css
:root {
  --border-width-default: 1px;

  --shadow-card: 0 8px 30px rgba(23, 76, 60, 0.07);
  --shadow-pill: 0 10px 30px rgba(23, 76, 60, 0.12);
  --shadow-popover: 0 16px 40px rgba(30, 40, 35, 0.16);
}
```

Use soft diffused botanical shadows to separate floating pill navigation and bento cards over the atmospheric canvas.

## 7. Flutter Token Mapping

Implement equivalent values through centralized tokens (`apps/mobile/lib/core/theme/freshly_tokens.dart` and `freshly_theme.dart`):

### `FreshlyColors` & `FreshlyGradients`
- `FreshlyColors.primary` (`0xFF174C3C`), `FreshlyColors.primaryDark` (`0xFF10372B`), `FreshlyColors.secondary` (`0xFFA8B8A0`), `FreshlyColors.accent` (`0xFFF2A65A`), `FreshlyColors.accentHover` (`0xFFE69645`), `FreshlyColors.ink` (`0xFF1E2823`).
- `FreshlyColors.background` (`0xFFF7F5EF`), `FreshlyColors.surface` (`0xFFFFFFFF`), `FreshlyColors.glassSurface` (`0x8FFFFFFF`), `FreshlyColors.glassBorder` (`0x9EFFFFFF`).
- `FreshlyColors.textPrimary` (`0xFF1E2823`), `FreshlyColors.textSecondary` (`0xFF526058`), `FreshlyColors.border` (`0xFFD5DDD6`).
- Semantic colors: `success` (`0xFF2F7D55`), `warning` (`0xFFD98B24`), `error` (`0xFFC84C43`), `info` (`0xFF547B9A`).
- `FreshlyGradients.atmosphere`: `LinearGradient` (`Alignment.topLeft` → `Alignment.bottomRight`) transitioning `Color(0xFF9AB8A2)` → `Color(0xFFCDE0D1)` → `Color(0xFFEAF2EC)` → `Color(0xFFF7F5EF)`, rendered by `FreshlyAtmosphericScaffold`.

### `FreshlyRadii` & `FreshlyElevation`
- `FreshlyRadii.pill` (`9999.0`), `FreshlyRadii.controlSm` (`10.0`), `FreshlyRadii.control` (`14.0`), `FreshlyRadii.inset` (`18.0`), `FreshlyRadii.card` (`24.0`), `FreshlyRadii.hero` (`28.0`).
- `FreshlyElevation`: soft diffused botanical shadows matching `--shadow-card`, `--shadow-pill`, and `--shadow-popover`.

### `ThemeData` & Navigation
- `ColorScheme`, `TextTheme`, and `IconTheme` bound to `FreshlyColors` and `Manrope` / `Inter` / `IBM Plex Mono`.
- `ElevatedButtonThemeData` and `OutlinedButtonThemeData` configured with `StadiumBorder()` (`pill` shape).
- `InputDecorationTheme` using `14px` corners (`FreshlyRadii.controlRadius`) and `#D5DDD6` borders.
- Transparent `AppBarTheme` over `FreshlyAtmosphericScaffold`, paired with `FreshlyFloatingNavBar` (`pill` floating bottom navigation bar).

### `ThemeExtension` & Bento Components
- Custom product-specific surfaces, priority tokens, and `FreshlyCardVariant` (`solid`, `glass` with `BackdropFilter` blur, `highlight`, `ink`), `FreshlyPillButton`, `FreshlyEyebrow`, and `FreshlyDotMeter`.

Do not let default Material colors replace
the approved Freshly palette.

## 8. Token Governance

1. Update this document when shared tokens change.
2. Update CSS variables and Flutter definitions together.
3. Avoid hardcoded brand colors inside feature components.
4. Keep semantic meanings consistent.
5. Document any intentional platform-specific exception.

The web and mobile applications must share the same
visual token contract.
