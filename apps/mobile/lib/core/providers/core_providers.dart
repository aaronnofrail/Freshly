import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';
import '../network/freshly_repositories.dart';
import '../storage/freshly_database.dart';
import '../storage/token_storage.dart';
import '../sync/sync_provider.dart';
import '../sync/sync_service.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return SecureTokenStorage();
});

final freshlyDatabaseProvider = Provider<FreshlyDatabase>((ref) {
  final db = FreshlyDatabase();
  ref.onDispose(() {
    db.close();
  });
  return db;
});

/// Callback holder so `FreshlyApiClient` can notify `AuthNotifier` on refresh failure
/// without creating circular Riverpod provider dependencies.
class SessionExpirationBridge {
  void Function()? onSessionExpired;
}

final sessionExpirationBridgeProvider =
    Provider<SessionExpirationBridge>((ref) {
  return SessionExpirationBridge();
});

final apiClientProvider = Provider<FreshlyApiClient>((ref) {
  final storage = ref.watch(tokenStorageProvider);
  final bridge = ref.watch(sessionExpirationBridgeProvider);
  return FreshlyApiClient(
    tokenStorage: storage,
    onSessionExpired: () => bridge.onSessionExpired?.call(),
  );
});

final syncServiceProvider = Provider<SyncService>((ref) {
  return SyncService(
    apiClient: ref.watch(apiClientProvider),
    database: ref.watch(freshlyDatabaseProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final syncControllerProvider =
    StateNotifierProvider<SyncController, SyncStateSnapshot>((ref) {
  return SyncController(syncService: ref.watch(syncServiceProvider));
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(apiClientProvider));
});

final householdRepositoryProvider = Provider<HouseholdRepository>((ref) {
  return HouseholdRepository(
    ref.watch(apiClientProvider),
    ref.watch(freshlyDatabaseProvider),
  );
});

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  return CatalogRepository(
    ref.watch(apiClientProvider),
    ref.watch(freshlyDatabaseProvider),
  );
});

final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return InventoryRepository(
    ref.watch(apiClientProvider),
    ref.watch(freshlyDatabaseProvider),
    ref.watch(syncServiceProvider),
  );
});

final plannerRepositoryProvider = Provider<PlannerRepository>((ref) {
  return PlannerRepository(ref.watch(apiClientProvider));
});

final scanRepositoryProvider = Provider<ScanRepository>((ref) {
  return ScanRepository(
    ref.watch(apiClientProvider),
    ref.watch(freshlyDatabaseProvider),
  );
});

final analyticsRepositoryProvider = Provider<AnalyticsRepository>((ref) {
  return AnalyticsRepository(ref.watch(apiClientProvider));
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(
    ref.watch(apiClientProvider),
    ref.watch(freshlyDatabaseProvider),
  );
});
