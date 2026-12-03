# Freshly Web Preview Mode Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a Chrome-only Freshly preview that reuses existing screens and design, serves local mock data, and leaves Android production providers and plugins unchanged.

**Architecture:** `main.dart` selects a preview `ProviderScope` only on Web. Preview overrides provide in-memory fixture state and local-only operations; a shared GoRouter maps the existing screens, while the development preview menu exposes their routes. Android uses the same screens/router with normal production providers and native-only routes.

**Tech Stack:** Flutter 3.32+, Dart 3.4+, Riverpod 2, GoRouter 14, Flutter test, existing Freshly models and theme.

**Spec:** `docs/superpowers/specs/2026-12-02-freshly-web-preview-design.md`

## Global Constraints

- Keep Android on existing production providers, repositories, database, storage, and plugin behavior.
- Do not add dependencies, replace Android implementations, or change the database schema.
- Reuse existing screens, shared widgets, theme, design tokens, and domain models.
- Keep preview fixture changes in memory for the session; do not make backend requests or persist preview data.
- Exclude camera/scanner from Web preview and do not claim Android plugin parity on Web.
- Do not recreate settings screens that are absent from `lib/`.

---

### Task 1: Add Preview Fixtures and Session State

**Files:**
- Create: `apps/mobile/lib/preview/preview_fixtures.dart`
- Create: `apps/mobile/lib/preview/preview_session.dart`
- Test: `apps/mobile/test/preview/preview_session_test.dart`

**Interfaces:**
- Produces `previewHouseholdId`, `previewInventoryItemId`, fixture `User`, `Household`, `InventoryItem`, `AppNotification`, and catalog lists.
- Produces `PreviewSessionState.initial()` with an active household, the fixture inventory list, notifications, and current user.
- Produces `PreviewSessionNotifier` with `selectHousehold(String id)`, `upsertInventoryItem(InventoryItem item)`, `markNotificationRead(String id)`, and `reset()`.
- Produces `previewSessionProvider`, a `StateNotifierProvider<PreviewSessionNotifier, PreviewSessionState>`.

- [ ] **Step 1: Write failing tests for fixture state and local mutations**

Create tests for the active household and sample inventory identifiers, selecting an existing household, adding an inventory item, marking one notification read, and resetting to the initial fixture state.

```dart
test('preview session starts with local household and inventory fixtures', () {
  final container = ProviderContainer();
  addTearDown(container.dispose);

  final state = container.read(previewSessionProvider);
  expect(state.activeHousehold.id, previewHouseholdId);
  expect(
    state.inventoryItems.any((item) => item.id == previewInventoryItemId),
    isTrue,
  );
});
```

- [ ] **Step 2: Run the focused test and confirm it fails because preview state is absent**

Run: `cd apps/mobile && flutter test test/preview/preview_session_test.dart`

Expected: compilation fails because the preview fixture and provider files do not exist yet.

- [ ] **Step 3: Implement typed fixtures and the in-memory session notifier**

Use the existing model constructors from `core/models/` and stable IDs:

```dart
const previewHouseholdId = 'preview-household';
const previewInventoryItemId = 'preview-milk';
```

Initialize the notifier from fixture constants. Each mutation must update only notifier state; it must not read `core_providers.dart`, open SQLite, or call a repository.

- [ ] **Step 4: Run the focused tests**

Run: `cd apps/mobile && flutter test test/preview/preview_session_test.dart`

Expected: all fixture and mutation tests pass.

- [ ] **Step 5: Commit the fixture/session unit**

```bash
git add apps/mobile/lib/preview/preview_fixtures.dart apps/mobile/lib/preview/preview_session.dart apps/mobile/test/preview/preview_session_test.dart
git commit -m "feat(mobile): add local preview fixtures" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

### Task 2: Override Existing Feature Providers for Preview

**Files:**
- Create: `apps/mobile/lib/preview/preview_overrides.dart`
- Test: `apps/mobile/test/preview/preview_overrides_test.dart`

**Interfaces:**
- Consumes `previewSessionProvider` and the existing feature provider/state types.
- Produces `List<Override> buildFreshlyPreviewOverrides()`.
- Overrides only preview-scope providers for auth, households, dashboard, inventory list/detail, household detail, planner, analytics, notifications, and catalog data.
- Uses the preview session as the single source of mutable fixture data. Preview implementations must not open the production database or make HTTP calls.

- [ ] **Step 1: Write failing tests for fixture-backed feature provider state**

Create a `ProviderContainer` with `buildFreshlyPreviewOverrides()` and assert that:

```dart
expect(container.read(householdProvider).activeHousehold?.id,
    previewHouseholdId);
expect(
  container.read(inventoryListProvider(previewHouseholdId)).items,
  isNotEmpty,
);
expect(container.read(notificationsProvider).notifications, isNotEmpty);
```

Also test that a preview inventory mutation changes the state visible to a newly read preview inventory provider, and that fixture catalog providers resolve without awaiting a backend.

- [ ] **Step 2: Run the focused test and confirm it fails**

Run: `cd apps/mobile && flutter test test/preview/preview_overrides_test.dart`

Expected: compilation fails because preview overrides are not implemented.

- [ ] **Step 3: Implement preview-only notifier and repository overrides**

Implement overrides for the feature state providers used by the existing screens. Reuse existing state classes and model instances. For forms or auth screens that call repositories directly, provide preview-only repository overrides that update or read `PreviewSessionNotifier`; do not alter production provider declarations. Return explicit local results for supported operations and keep unsupported operations disabled in the preview UI.

- [ ] **Step 4: Run focused override tests**

Run: `cd apps/mobile && flutter test test/preview/preview_overrides_test.dart`

Expected: fixture state is available with no API, database, or platform-channel access; local mutations are visible in the preview session.

- [ ] **Step 5: Commit preview overrides**

```bash
git add apps/mobile/lib/preview/preview_overrides.dart apps/mobile/test/preview/preview_overrides_test.dart
git commit -m "feat(mobile): mock feature providers in web preview" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

### Task 3: Add Shared Routes and Preview Navigation

**Files:**
- Create: `apps/mobile/lib/app.dart`
- Create: `apps/mobile/lib/core/router/freshly_router.dart`
- Create: `apps/mobile/lib/preview/preview_navigation.dart`
- Test: `apps/mobile/test/preview/preview_navigation_test.dart`

**Interfaces:**
- Produces `GoRouter createFreshlyRouter({required bool previewMode})`.
- Maps `/`, `/login`, `/register`, `/forgot-password`, `/reset-password`, `/onboarding`, `/households`, `/households/:householdId`, `/dashboard`, `/inventory`, `/inventory/new`, `/inventory/:itemId`, `/inventory/:itemId/edit`, `/planner`, `/analytics`, and `/notifications` to their existing screen constructors.
- Excludes `/scan` and `/scan/review` from preview routes; these paths display an explicit Web Preview unavailability message.
- Handles `/settings` and `/settings/sync-queue` with an explicit unavailable-route response because those screens do not exist.
- Produces `FreshlyApp({required bool previewMode})` using `MaterialApp.router`, `buildFreshlyTheme()`, and the router above.
- Adds a preview-only page menu for direct navigation to supported routes; no production Android navigation chrome is added.

- [ ] **Step 1: Write failing widget tests for route mapping and preview navigation**

Test that the root route renders the existing `LandingScreen`, the preview menu can open the existing dashboard and inventory list screens, a parameterized inventory route receives `previewInventoryItemId`, and `/scan` displays the unavailable message.

```dart
testWidgets('preview root renders the existing landing screen',
    (tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: buildFreshlyPreviewOverrides(),
      child: const FreshlyApp(previewMode: true),
    ),
  );
  await tester.pumpAndSettle();

  expect(find.text('Household Food Intelligence'), findsOneWidget);
});
```

- [ ] **Step 2: Run the focused widget test and confirm it fails**

Run: `cd apps/mobile && flutter test test/preview/preview_navigation_test.dart`

Expected: compilation fails because the app/router/navigation files do not exist.

- [ ] **Step 3: Implement shared GoRouter routes and Web-only preview menu**

Use the existing screen constructors and path parameters. Keep scanner imports out of the preview route list. Use `GoRouter.errorBuilder` or an explicit preview fallback widget for missing/disabled destinations; do not add replacement feature screens.

- [ ] **Step 4: Run navigation tests**

Run: `cd apps/mobile && flutter test test/preview/preview_navigation_test.dart`

Expected: existing screens render through the router, fixture IDs resolve, and unavailable routes are explicit.

- [ ] **Step 5: Commit router and preview navigation**

```bash
git add apps/mobile/lib/app.dart apps/mobile/lib/core/router/freshly_router.dart apps/mobile/lib/preview/preview_navigation.dart apps/mobile/test/preview/preview_navigation_test.dart
git commit -m "feat(mobile): add preview navigation routes" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

### Task 4: Add Entry Point, Web Scaffold, Docs, and Verify Chrome

**Files:**
- Create: `apps/mobile/lib/main.dart`
- Create: `apps/mobile/lib/preview/preview_app.dart`
- Create: `apps/mobile/web/` Flutter Web scaffold
- Modify: `apps/mobile/README.md`
- Test: `apps/mobile/test/preview/preview_app_test.dart`

**Interfaces:**
- `main()` selects preview-only overrides when `kIsWeb` is true and production providers otherwise.
- Produces `FreshlyPreviewApp`, which wraps `FreshlyApp(previewMode: true)` with `buildFreshlyPreviewOverrides()`.
- Web Preview starts at `/`; Android starts the same Freshly app with production providers and native routes enabled.
- README documents `flutter run -d chrome`, local mock behavior, and camera/scanner limitations.

- [ ] **Step 1: Write failing startup test**

Pump `const FreshlyPreviewApp()` and verify the landing content appears without an API URL or device plugin.

```dart
testWidgets('web preview starts on landing without backend services',
    (tester) async {
  await tester.pumpWidget(const FreshlyPreviewApp());
  await tester.pumpAndSettle();

  expect(find.text('Household Food Intelligence'), findsOneWidget);
});
```

- [ ] **Step 2: Run the focused startup test and confirm it fails**

Run: `cd apps/mobile && flutter test test/preview/preview_app_test.dart`

Expected: compilation fails because `FreshlyPreviewApp` and its preview override setup are not implemented.

- [ ] **Step 3: Generate Web scaffolding and implement platform selection**

From `apps/mobile/`, run `flutter create --platforms web .` only after confirming `web/` is still absent. Implement `FreshlyPreviewApp` so it wraps `FreshlyApp(previewMode: true)` with `buildFreshlyPreviewOverrides()`. Implement `main()` so Web runs `FreshlyPreviewApp` and Android runs `FreshlyApp(previewMode: false)` in an ordinary `ProviderScope`. Do not modify dependency manifests or native platform files.

- [ ] **Step 4: Document and test startup**

Update the mobile README with the Chrome run command and the preview limitations. Run:

```bash
cd apps/mobile
flutter test test/preview/preview_app_test.dart
flutter analyze
flutter test
```

Expected: focused startup test, analyzer, and all tests pass. Inspect `git status` and retain only Web scaffold output plus the planned source/test/doc files.

- [ ] **Step 5: Smoke-test Chrome**

Run: `cd apps/mobile && flutter run -d chrome`

Expected: Freshly landing loads without an API; preview navigation opens existing screens with local fixture data; camera/scanner and absent settings routes show explicit unavailable messages.

- [ ] **Step 6: Commit entry point and Web preview**

```bash
git add apps/mobile/lib/main.dart apps/mobile/lib/app.dart apps/mobile/lib/preview/preview_app.dart apps/mobile/web apps/mobile/README.md apps/mobile/test/preview/preview_app_test.dart
git commit -m "feat(mobile): enable local web preview" -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

## Self-Review

- Spec coverage: Android isolation is covered by Tasks 3–4; local fixtures and local-only interactions by Tasks 1–2; existing screen reuse and navigation by Task 3; Web scaffolding and documentation by Task 4; analyzer/tests/Chrome smoke test by Task 4.
- Placeholder scan: no TBD/TODO steps. Test IDs, provider names, paths, commands, and expected results are specified.
- Type consistency: the override factory is `List<Override> buildFreshlyPreviewOverrides()`; `FreshlyApp` takes the named `bool previewMode`; the router factory takes the same named argument.
