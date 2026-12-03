# Freshly Global Motion System Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Unify Freshly's custom motion around pop/fade/scale without slides and set the standalone preview viewport to 396×660.

**Architecture:** Add a focused `FreshlyMotion` token definition for the curves, scale endpoints, and explicit durations used by the app's custom transitions. Reuse it in the existing route, dialog, card, button, and preview-navigation animations; replace the navbar's moving indicator with a fixed-position fade/pop. Keep viewport sizing in the preview app root and verify it independently.

**Tech Stack:** Flutter, Dart, Flutter widget tests, Next.js preview build script.

**Spec:** [2026-12-03-freshly-global-motion-design.md](../specs/2026-12-03-freshly-global-motion-design.md)

## Global Constraints

- Use opacity and scale for entry, exit, and press feedback; do not translate content along either axis.
- Keep motion parameters in a shared `FreshlyMotion` definition instead of repeating durations and curves across components.
- Respect `MediaQuery.disableAnimations` for every custom animation.
- Animate content as a group. Text inside a card follows the card; other text follows its page or section. Do not animate individual words or characters.
- Preserve the existing Freshly colors, layouts, navigation, and behavior.
- Render the app at exactly 396×660 logical pixels when the browser has enough space.
- In smaller windows, fit the same aspect ratio inside the available width and height, center it, and do not crop it.
- Preserve all unrelated changes already present in the worktree.
- The preview remains a direct phone-sized app view without a surrounding webpage frame.

---

## File Map

- Create `apps/mobile/lib/core/theme/freshly_motion.dart` for shared curves, durations, and scale endpoints.
- Modify `apps/mobile/lib/core/theme/freshly_theme.dart` and `apps/mobile/lib/core/widgets/freshly_pop_dialog.dart` to consume motion tokens while retaining fade/scale behavior.
- Modify `apps/mobile/lib/core/widgets/freshly_widgets.dart` so `FreshlyCard` and `FreshlyPillButton` use the shared tokens and continue honoring reduced motion.
- Modify `apps/mobile/lib/preview/preview_app.dart` to use fixed-position fade/pop navigation indicators and the 396×660 fit-inside viewport.
- Update `apps/mobile/test/core/theme/freshly_theme_test.dart`, `apps/mobile/test/core/widgets/freshly_motion_test.dart`, and `apps/mobile/test/preview/preview_navigation_test.dart` for route, dialog/widget, navbar, viewport, and reduced-motion behavior.

## Task 1: Centralize Existing App Motion

**Files:**
- Create: `apps/mobile/lib/core/theme/freshly_motion.dart`
- Modify: `apps/mobile/lib/core/theme/freshly_theme.dart`
- Modify: `apps/mobile/lib/core/widgets/freshly_pop_dialog.dart`
- Modify: `apps/mobile/lib/core/widgets/freshly_widgets.dart`
- Test: `apps/mobile/test/core/theme/freshly_theme_test.dart`
- Test: `apps/mobile/test/core/widgets/freshly_motion_test.dart`

**Interfaces:**
- Produces `FreshlyMotion` with role-specific durations, scale endpoints, and named pop, settle, and press curves.
- Consumes the existing `MediaQuery.disableAnimations` checks in each component; do not introduce a second animation policy.

- [ ] **Step 1: Confirm the existing motion regression tests**

Extend the focused tests before refactoring: keep the current route/card/button
checks, assert that the dialog uses fade/scale without slide, and assert that
route, dialog, card, and button transitions render without custom transitions
when `disableAnimations` is true.

Run:

```bash
cd apps/mobile
flutter test test/core/theme/freshly_theme_test.dart test/core/widgets/freshly_motion_test.dart
```

Expected: existing route, card entrance, press-scale, and reduced-motion tests pass before the refactor.

- [ ] **Step 2: Define the shared motion tokens**

Create `freshly_motion.dart` with the values already used by the current components:

```dart
import 'package:flutter/animation.dart';

abstract final class FreshlyMotion {
  static const routeScaleBegin = 0.96;
  static const dialogScaleBegin = 0.92;
  static const cardScaleBegin = 0.97;
  static const cardPressScale = 0.985;
  static const buttonPressScale = 0.95;
  static const navigationIconScaleBegin = 0.8;

  static const cardEntryDuration = Duration(milliseconds: 380);
  static const dialogDuration = Duration(milliseconds: 220);
  static const pressDuration = Duration(milliseconds: 120);
  static const navigationIconDuration = Duration(milliseconds: 240);

  static const Curve popCurve = Curves.easeOutBack;
  static const Curve settleCurve = Curves.easeInCubic;
  static const Curve smoothCurve = Curves.easeOutCubic;
}
```

- [ ] **Step 3: Replace duplicated route and dialog values**

In `freshly_theme.dart`, use `FreshlyMotion.routeScaleBegin`, `popCurve`, and `settleCurve`. In `freshly_pop_dialog.dart`, use `dialogDuration`, `dialogScaleBegin`, `popCurve`, and `settleCurve`. Preserve the existing `disableAnimations` fast path and the existing fade transition.

- [ ] **Step 4: Replace duplicated card and button values**

In `freshly_widgets.dart`, use `cardEntryDuration`, `cardScaleBegin`,
`cardPressScale`, `buttonPressScale`, `pressDuration`, `popCurve`, and
`smoothCurve` for the existing entrance and press feedback. The scale endpoints
remain `0.985` for the card and `0.95` for the button.

- [ ] **Step 5: Keep the behavior tests green**

Run:

```bash
cd apps/mobile
flutter test test/core/theme/freshly_theme_test.dart test/core/widgets/freshly_motion_test.dart
```

Expected: routes, dialogs, and cards still use fade and scale; the app widgets contain no `SlideTransition`; press feedback reaches its existing scale values; reduced motion skips custom transitions.

- [ ] **Step 6: Review and commit only this task's changes**

Inspect the diff and staged paths before committing. Do not stage unrelated pre-existing changes in the dirty worktree. If this task's changes can be isolated, commit them with:

```bash
git commit -m "refactor: centralize Freshly motion tokens" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

## Task 2: Replace Navbar Indicator Slide With Pop/Fade

**Files:**
- Modify: `apps/mobile/lib/preview/preview_app.dart`
- Modify: `apps/mobile/lib/core/theme/freshly_motion.dart`
- Test: `apps/mobile/test/preview/preview_navigation_test.dart`

**Interfaces:**
- Consumes `FreshlyMotion` from Task 1.
- Produces one keyed active indicator within each navigation destination; each indicator remains anchored to its own destination throughout selection changes.

- [ ] **Step 1: Change the navigation test to assert stationary indicators**

Update the inventory-tap portion of `preview_navigation_test.dart` to check the keyed dashboard and inventory indicators during the transition. At an intermediate pump, assert each indicator's center remains aligned with its own destination; after settling, assert only inventory's indicator remains. Remove assertions that expect an intermediate center between the two destinations.

- [ ] **Step 2: Run the focused test and confirm it detects the old slide**

Run:

```bash
cd apps/mobile
flutter test test/preview/preview_navigation_test.dart
```

Expected: FAIL because the current single `AnimatedAlign` indicator cannot satisfy the new per-destination, stationary-indicator assertions.

- [ ] **Step 3: Add a shared navigation-indicator token**

Add a 300 ms navigation-indicator duration and a `0.88` scale start to `FreshlyMotion`; use the shared pop and settle curves for its enter and exit.

- [ ] **Step 4: Animate each destination's indicator in place**

Remove the root `AnimatedAlign` indicator from the `Stack`. Add a keyed `AnimatedSwitcher` to each destination slot. Its selected child is a fixed-size orange rounded `Container`; its inactive child is `SizedBox.shrink()`. The transition builder must combine `FadeTransition` and `ScaleTransition` only:

```dart
return FadeTransition(
  opacity: animation,
  child: ScaleTransition(
    scale: Tween<double>(
      begin: FreshlyMotion.navigationIndicatorScaleBegin,
      end: 1,
    ).animate(
      CurvedAnimation(parent: animation, curve: FreshlyMotion.popCurve),
    ),
    child: child,
  ),
);
```

Use `navigationIconDuration` and `navigationIconScaleBegin` in the existing
active-icon switcher as well. Keep the indicator behind the existing `InkWell`
content, preserve the current selected colors and hit areas, and use zero
duration when reduced motion is enabled.

- [ ] **Step 5: Verify the navbar test passes**

Run:

```bash
cd apps/mobile
flutter test test/preview/preview_navigation_test.dart
```

Expected: the old and new indicators fade/pop in place, the selected icon still fades/scales, routes still navigate, and there is no position interpolation or slide transition.

- [ ] **Step 6: Review and commit only this task's changes**

Inspect the diff and staged paths. Preserve unrelated worktree edits. If the task's changes can be isolated, commit them with:

```bash
git commit -m "fix: pop active navbar indicator in place" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

## Task 3: Set the Standalone Preview Viewport to 396×660

**Files:**
- Modify: `apps/mobile/lib/preview/preview_app.dart`
- Test: `apps/mobile/test/preview/preview_navigation_test.dart`

**Interfaces:**
- Keeps the existing `preview-app-viewport` key and centered fit-inside behavior.
- Changes the base viewport from 390×844 to exactly 396×660 logical pixels.

- [ ] **Step 1: Update viewport expectations first**

In the viewport test, change the large-browser expectation to `const Size(396, 660)`. For a 320×640 browser, assert the viewport fits at `Size(320, 320 * 660 / 396)` and remains centered at `Offset(160, 320)`.

- [ ] **Step 2: Run the focused test and confirm the old size fails**

Run:

```bash
cd apps/mobile
flutter test test/preview/preview_navigation_test.dart
```

Expected: FAIL because the current preview root still uses a 390×844 base viewport.

- [ ] **Step 3: Update the preview root dimensions**

In `FreshlyPreviewApp.builder`, use 396 and 660 as the base dimensions in the existing minimum-scale calculation. Keep the calculated size ratio-preserving, centered, and bounded by both available browser dimensions:

```dart
final scale = math.min(
  1.0,
  math.min(constraints.maxWidth / 396, constraints.maxHeight / 660),
);
final viewportSize = Size(396 * scale, 660 * scale);
```

- [ ] **Step 4: Verify large and compact viewport behavior**

Run:

```bash
cd apps/mobile
flutter test test/preview/preview_navigation_test.dart
```

Expected: the large browser gets exactly 396×660, the 320×640 browser gets a proportional fit, and existing navigation/content-boundary checks still pass.

- [ ] **Step 5: Review and commit only this task's changes**

Inspect the diff and staged paths. Preserve unrelated worktree edits. If the task's changes can be isolated, commit them with:

```bash
git commit -m "fix: size app preview to 396 by 660" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

## Task 4: Run Full Flutter and Preview Validation

**Files:**
- Verify: all files listed above; no additional implementation changes expected.

- [ ] **Step 1: Format the changed Dart files**

```bash
cd apps/mobile
dart format lib/core/theme/freshly_motion.dart lib/core/theme/freshly_theme.dart lib/core/widgets/freshly_pop_dialog.dart lib/core/widgets/freshly_widgets.dart lib/preview/preview_app.dart test/core/theme/freshly_theme_test.dart test/core/widgets/freshly_motion_test.dart test/preview/preview_navigation_test.dart
```

- [ ] **Step 2: Run the full Flutter test suite and analyzer**

```bash
cd apps/mobile
flutter test
dart analyze
```

Expected: all tests pass and analysis reports no issues.

- [ ] **Step 3: Build the web preview**

```bash
cd apps/web
pnpm preview:prepare
```

Expected: the Flutter web preview builds successfully under the existing same-origin preview path.

- [ ] **Step 4: Check for regressions in transition primitives**

```bash
rg "AnimatedAlign|SlideTransition|AnimatedSlide" apps/mobile/lib/core/theme/freshly_theme.dart apps/mobile/lib/core/widgets/freshly_pop_dialog.dart apps/mobile/lib/core/widgets/freshly_widgets.dart apps/mobile/lib/preview/preview_app.dart
```

Expected: no app-authored slide/translation primitive remains in the reviewed motion components; the navbar indicator is implemented only with fade and scale.
