# Freshly Mobile (Flutter Android-First)

Freshly mobile client built with Flutter 3.x / Dart 3.x, Riverpod, `go_router`, Dio, `flutter_secure_storage`, and SQLite (`sqflite`).

## Configuration

Pass the API base URL at build/run time:

```bash
flutter run --dart-define=FRESHLY_API_BASE_URL=http://10.0.2.2:8080/api/v1
```

Defaults to `http://10.0.2.2:8080/api/v1` (Android Emulator host loopback).

## Local Web Preview

The Chrome preview uses the existing screens with local in-memory fixture data. It does not call the backend, open SQLite, or use secure storage. Android continues to use the normal production providers and Android scanner routes:

```bash
cd apps/mobile
flutter run -d chrome
```

The preview opens with a branded splash screen, then a sign-in form prefilled with mock account details. Use “Create account” to view the prefilled registration form; both actions enter the fixture dashboard as Arundaffa Nahara. Native app forms remain blank and use the production authentication provider. Use the bottom navigation to explore inventory, planner, analytics, notifications, and households. Camera scanning and sync-queue/settings flows are intentionally unavailable. This is a UI preview only; SQLite (`sqflite`), secure storage, and camera/image-picker functionality remain Android-first and are not verified as working on Web.

## Architecture Overview

- `lib/core/theme/` — Botanical Intelligence design tokens (`freshly_tokens.dart`) and Material 3 theme (`freshly_theme.dart`).
- `lib/core/models/` — OpenAPI 3.1-aligned immutable domain models and enums (`packages/contracts/openapi/openapi.yaml`).
- `lib/core/storage/` — `flutter_secure_storage` token/session persistence.
- `lib/core/network/` — Dio HTTP client with Bearer auth interceptor, single-flight `/auth/refresh` token rotation, and typed `ApiException`.
- `lib/core/offline/` — SQLite cache (`households`, `storage_locations`, `food_categories`, `measurement_units`, `inventory_items`, `inventory_transactions`, `pending_operations`, `sync_cursors`) and operation-based delta sync (`POST /sync/devices`, `POST /sync/operations`, `GET /sync/changes`).
- `lib/core/widgets/` — Shared accessible UI components (status badges, sync banner, cards, date blocks, empty/error states).
- `lib/features/` — Auth, Onboarding, Households, Dashboard, Inventory, AI Scan Review, Planner, Analytics & History, Notifications, Settings & Help.

## Verification

```bash
cd apps/mobile
flutter pub get
flutter analyze
flutter test
```
