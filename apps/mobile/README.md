# Freshly Mobile (Flutter Android-First)

Freshly mobile client built with Flutter 3.x / Dart 3.x, Riverpod, `go_router`, Dio, `flutter_secure_storage`, and SQLite (`sqflite`).

## Configuration

Pass the API base URL at build/run time:

```bash
flutter run --dart-define=FRESHLY_API_BASE_URL=http://10.0.2.2:8080/api/v1
```

Defaults to `http://10.0.2.2:8080/api/v1` (Android Emulator host loopback).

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
