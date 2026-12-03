import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../core/network/freshly_repositories.dart';
import '../core/models/household_models.dart';
import '../core/providers/core_providers.dart';
import '../core/storage/token_storage.dart';
import '../core/sync/sync_provider.dart';
import '../features/auth/auth_provider.dart';
import '../features/households/household_provider.dart';
import 'preview_fixtures.dart';
import 'preview_repositories.dart';
import 'preview_session.dart';

List<Override> buildFreshlyPreviewOverrides() {
  final session = PreviewSessionNotifier();
  final storage = InMemoryTokenStorage();
  final database = PreviewFreshlyDatabase();
  final api = FreshlyApiClient(tokenStorage: storage);
  final syncService = PreviewSyncService(
    apiClient: api,
    database: database,
    tokenStorage: storage,
  );
  final syncController = SyncController(syncService: syncService);

  return [
    previewSessionProvider.overrideWith((ref) => session),
    tokenStorageProvider.overrideWithValue(storage),
    freshlyDatabaseProvider.overrideWithValue(database),
    apiClientProvider.overrideWithValue(api),
    syncServiceProvider.overrideWithValue(syncService),
    syncControllerProvider.overrideWith((ref) => syncController),
    authRepositoryProvider.overrideWithValue(PreviewAuthRepository(api)),
    householdRepositoryProvider.overrideWithValue(
      PreviewHouseholdRepository(api, database, session),
    ),
    catalogRepositoryProvider.overrideWithValue(
      PreviewCatalogRepository(api, database, session),
    ),
    inventoryRepositoryProvider.overrideWithValue(
      PreviewInventoryRepository(api, database, syncService, session),
    ),
    plannerRepositoryProvider.overrideWithValue(
      PreviewPlannerRepository(api, session),
    ),
    analyticsRepositoryProvider.overrideWithValue(
      PreviewAnalyticsRepository(api, session),
    ),
    notificationRepositoryProvider.overrideWithValue(
      PreviewNotificationRepository(api, database, session),
    ),
    authProvider.overrideWith((ref) {
      final notifier = _PreviewAuthNotifier(
        repository: ref.watch(authRepositoryProvider),
        previewTokenStorage: storage,
        database: database,
      );
      return notifier;
    }),
    householdProvider.overrideWith((ref) {
      return _PreviewHouseholdNotifier(
        repository: ref.watch(householdRepositoryProvider),
        tokenStorage: storage,
        syncController: syncController,
        session: session,
      );
    }),
  ];
}

class _PreviewAuthNotifier extends AuthNotifier {
  _PreviewAuthNotifier({
    required AuthRepository repository,
    required TokenStorage previewTokenStorage,
    required super.database,
  })  : _previewTokenStorage = previewTokenStorage,
        super(
          authRepository: repository,
          tokenStorage: previewTokenStorage,
        ) {
    state = AuthState(
      status: AuthStatus.authenticated,
      user: previewUser,
    );
  }

  @override
  Future<void> logout({bool revokeAll = false}) async {
    await _previewTokenStorage.clearSession();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  final TokenStorage _previewTokenStorage;
}

class _PreviewHouseholdNotifier extends HouseholdNotifier {
  _PreviewHouseholdNotifier({
    required super.repository,
    required super.tokenStorage,
    required super.syncController,
    required this.session,
  }) {
    state = HouseholdState(
      households: previewHouseholds,
      activeHouseholdId: previewHouseholdId,
      hasLoaded: true,
    );
  }

  final PreviewSessionNotifier session;

  @override
  Future<void> selectHousehold(String householdId) async {
    session.selectHousehold(householdId);
    await super.selectHousehold(householdId);
  }

  @override
  Future<Household?> createHousehold({
    required String name,
    String timezone = 'UTC',
  }) async {
    final created = await super.createHousehold(name: name, timezone: timezone);
    if (created != null) session.selectHousehold(created.id);
    return created;
  }
}
