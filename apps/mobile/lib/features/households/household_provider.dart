import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/enums.dart';
import '../../core/models/household_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/freshly_repositories.dart';
import '../../core/providers/core_providers.dart';
import '../../core/storage/token_storage.dart';
import '../../core/sync/sync_provider.dart';

class HouseholdState {
  const HouseholdState({
    this.households = const [],
    this.activeHouseholdId,
    this.isLoading = false,
    this.hasLoaded = false,
    this.fromCache = false,
    this.errorMessage,
  });

  final List<Household> households;
  final String? activeHouseholdId;
  final bool isLoading;
  final bool hasLoaded;
  final bool fromCache;
  final String? errorMessage;

  Household? get activeHousehold {
    if (activeHouseholdId == null) return null;
    for (final h in households) {
      if (h.id == activeHouseholdId) return h;
    }
    return null;
  }

  bool get hasActiveHousehold => activeHousehold != null;

  HouseholdState copyWith({
    List<Household>? households,
    String? activeHouseholdId,
    bool clearActiveHousehold = false,
    bool? isLoading,
    bool? hasLoaded,
    bool? fromCache,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HouseholdState(
      households: households ?? this.households,
      activeHouseholdId: clearActiveHousehold
          ? null
          : (activeHouseholdId ?? this.activeHouseholdId),
      isLoading: isLoading ?? this.isLoading,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      fromCache: fromCache ?? this.fromCache,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class HouseholdNotifier extends StateNotifier<HouseholdState> {
  HouseholdNotifier({
    required HouseholdRepository repository,
    required TokenStorage tokenStorage,
    required SyncController syncController,
  })  : _repo = repository,
        _storage = tokenStorage,
        _sync = syncController,
        super(const HouseholdState());

  final HouseholdRepository _repo;
  final TokenStorage _storage;
  final SyncController _sync;

  Future<void> loadHouseholds() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final storedId = await _storage.getActiveHouseholdId();
      final res = await _repo.listHouseholds(status: HouseholdStatus.active);
      final list = res.households;

      String? selectedId = storedId;
      if (selectedId == null || !list.any((h) => h.id == selectedId)) {
        selectedId = list.isNotEmpty ? list.first.id : null;
        await _storage.saveActiveHouseholdId(selectedId);
      }

      if (res.fromCache) {
        _sync.markOffline();
      } else {
        _sync.markOnline();
      }
      await _sync.setHouseholdScope(selectedId);

      state = HouseholdState(
        households: list,
        activeHouseholdId: selectedId,
        isLoading: false,
        hasLoaded: true,
        fromCache: res.fromCache,
      );
    } on ApiException catch (e) {
      state = state.copyWith(
        isLoading: false,
        hasLoaded: true,
        errorMessage: e.message,
      );
    }
  }

  Future<void> selectHousehold(String householdId) async {
    await _storage.saveActiveHouseholdId(householdId);
    state = state.copyWith(activeHouseholdId: householdId);
    await _sync.setHouseholdScope(householdId);
  }

  Future<Household?> createHousehold({
    required String name,
    String timezone = 'UTC',
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final created = await _repo.createHousehold(
        name: name,
        timezone: timezone,
      );
      await _storage.saveActiveHouseholdId(created.id);
      final updatedList = [...state.households, created];
      await _sync.setHouseholdScope(created.id);
      state = HouseholdState(
        households: updatedList,
        activeHouseholdId: created.id,
        isLoading: false,
        hasLoaded: true,
      );
      return created;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return null;
    }
  }

  Future<bool> acceptInvitation(String token) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final member = await _repo.acceptInvitation(token);
      await _storage.saveActiveHouseholdId(member.householdId);
      await loadHouseholds();
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    }
  }

  void clear() {
    state = const HouseholdState();
  }
}

final householdProvider =
    StateNotifierProvider<HouseholdNotifier, HouseholdState>((ref) {
  return HouseholdNotifier(
    repository: ref.watch(householdRepositoryProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
    syncController: ref.watch(syncControllerProvider.notifier),
  );
});

/// Shared catalog data (categories & units) cached in SQLite.
final foodCategoriesProvider = FutureProvider<List<FoodCategory>>((ref) {
  return ref.watch(catalogRepositoryProvider).listCategories();
});

final measurementUnitsProvider = FutureProvider<List<MeasurementUnit>>((ref) {
  return ref.watch(catalogRepositoryProvider).listUnits();
});

final storageLocationsProvider =
    FutureProvider.family<List<StorageLocation>, String>((ref, householdId) {
  return ref.watch(catalogRepositoryProvider).listStorageLocations(householdId);
});
