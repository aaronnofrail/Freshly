# Freshly Web Preview Mode Design

## Goal

Allow a developer on macOS to run `flutter run -d chrome` and browse the
existing Freshly UI using local mock data, without requiring an API or changing
the Android implementation.

## Scope

- Add `lib/main.dart` as the application entry point.
- Keep Android on the existing production providers, repositories, database,
  storage, and plugin behavior.
- Select a Web-only preview runtime when `kIsWeb` is true.
- Reuse existing screens, shared widgets, theme, design tokens, and domain
  models.
- Provide fixture-backed, in-memory preview state and a development-only
  navigation menu so existing screens can be visited directly.
- Make supported preview interactions update local session state only.
- Add Flutter Web project scaffolding because `apps/mobile/web/` does not
  currently exist.
- Document how to start preview and the feature limitations.

## Out of Scope

- Reworking the production dependency-injection or repository architecture.
- Changing database schemas, SQLite implementation, or Android plugin setup.
- Adding dependencies or replacing Android implementations for Web.
- Reimplementing screens that already exist.
- Camera capture, scanner review/upload, and settings screens that do not
  exist in the current source tree.
- Persisting mock changes across browser reloads or making real backend calls.

## Architecture

`main.dart` selects the preview container only for Web. The preview code lives
under `lib/preview/` and supplies Riverpod overrides with local fixtures and
mock behavior. Android uses the normal providers and plugin-backed
implementations without preview overrides.

A shared GoRouter configuration maps paths to the existing screen widgets.
The Web preview starts at `/` on `LandingScreen`; a preview-only navigation
menu makes all supported screens discoverable without adding navigation UI to
the production Android experience. Parameterized routes use stable fixture
IDs. Existing screen paths without a corresponding screen receive a clear
not-available route response rather than a newly invented feature screen.

The preview overrides must prevent screen construction and preview actions
from creating API requests, opening SQLite, or accessing Android-only plugins.
Fixture mutations are held in memory for the lifetime of the preview session
and reset on reload. Existing screen widgets remain responsible for their
normal presentation.

## Web Feature Boundary

Preview routes cover the existing auth, household/onboarding, dashboard,
inventory, planner, analytics, and notifications screens. Scanner/camera routes
are excluded from the Web preview because those flows use native file APIs and
plugins. Settings and sync-queue destinations are not implemented because no
such screens exist in `lib/`.

The preview does not claim that Android features work in the browser. The
Android build continues to use its existing `sqflite`, secure storage, and
image picker behavior. No Web SQLite adapter or alternate database is added
for this preview.

## Validation

- Run `flutter analyze` and `flutter test` from `apps/mobile/`.
- Run `flutter run -d chrome` and verify the landing screen starts without an
  API, SQLite, or secure-storage request.
- Use the preview navigation menu to open representative screens and verify
  fixture data and local-only interactions.
- Confirm camera/scanner destinations fail with an explicit unavailable
  message and do not load their native dependencies in the Web preview.
