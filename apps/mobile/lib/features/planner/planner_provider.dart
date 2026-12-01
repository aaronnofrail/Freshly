import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/feature_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/freshly_repositories.dart';
import '../../core/providers/core_providers.dart';
import '../../core/sync/sync_provider.dart';
import '../auth/auth_provider.dart';
import '../dashboard/dashboard_provider.dart';
import '../inventory/inventory_provider.dart';

class PlannerState {
  const PlannerState({
    this.recommendations = const [],
    this.disclaimer =
        'Recommendations do not automatically modify inventory. Record consumption explicitly after use.',
    this.categoryId,
    this.storageLocationId,
    this.isLoading = false,
    this.isMutating = false,
    this.errorMessage,
  });

  final List<PlannerRecommendation> recommendations;
  final String disclaimer;
  final String? categoryId;
  final String? storageLocationId;
  final bool isLoading;
  final bool isMutating;
  final String? errorMessage;

  bool get hasActiveFilters =>
      categoryId != null || storageLocationId != null;

  PlannerState copyWith({
    List<PlannerRecommendation>? recommendations,
    String? disclaimer,
    String? categoryId,
    bool clearCategory = false,
    String? storageLocationId,
    bool clearStorageLocation = false,
    bool? isLoading,
    bool? isMutating,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PlannerState(
      recommendations: recommendations ?? this.recommendations,
      disclaimer: disclaimer ?? this.disclaimer,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      storageLocationId: clearStorageLocation
          ? null
          : (storageLocationId ?? this.storageLocationId),
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class PlannerNotifier extends StateNotifier<PlannerState> {
  PlannerNotifier({
    required this.householdId,
    required PlannerRepository plannerRepository,
    required InventoryRepository inventoryRepository,
    required SyncController syncController,
    required Ref ref,
  })  : _plannerRepo = plannerRepository,
        _inventoryRepo = inventoryRepository,
        _sync = syncController,
        _ref = ref,
        super(const PlannerState()) {
    load();
  }

  final String householdId;
  final PlannerRepository _plannerRepo;
  final InventoryRepository _inventoryRepo;
  final SyncController _sync;
  final Ref _ref;

  Future<void> load() async {
    if (householdId.isEmpty) {
      state = const PlannerState();
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final payload = await _plannerRepo.getRecommendations(
        householdId,
        limit: 50,
        categoryId: state.categoryId,
        storageLocationId: state.storageLocationId,
      );
      _sync.markOnline();
      state = state.copyWith(
        recommendations: payload.recommendations,
        disclaimer: payload.disclaimer,
        isLoading: false,
      );
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        _sync.markOffline();
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.isNetworkError
            ? 'Planner recommendations require a network connection. You can still browse and update your cached inventory.'
            : e.message,
      );
    }
  }

  Future<void> setFilters({
    String? categoryId,
    bool clearCategory = false,
    String? storageLocationId,
    bool clearStorageLocation = false,
  }) async {
    state = state.copyWith(
      categoryId: categoryId,
      clearCategory: clearCategory,
      storageLocationId: storageLocationId,
      clearStorageLocation: clearStorageLocation,
    );
    await load();
  }

  Future<void> resetFilters() async {
    state = state.copyWith(
      clearCategory: true,
      clearStorageLocation: true,
    );
    await load();
  }

  /// Explicitly records user-confirmed consumption for a recommended item.
  /// Never called automatically; requires user confirmation in the UI.
  Future<({bool ok, bool queuedOffline, String? error})> confirmConsumption({
    required String inventoryItemId,
    required double quantity,
    String? notes,
  }) async {
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      final itemRes = await _inventoryRepo.getInventoryItem(inventoryItemId);
      final actorUserId = _ref.read(authProvider).user?.id ?? '';
      final result = await _inventoryRepo.recordConsumption(
        item: itemRes.item,
        actorUserId: actorUserId,
        quantity: quantity,
        notes: notes,
      );

      if (result.queuedOffline) {
        _sync.markOffline();
      } else {
        _sync.markOnline();
      }
      await _sync.refreshQueueState();
      _ref.invalidate(inventoryListProvider(householdId));
      _ref.invalidate(dashboardProvider(householdId));
      state = state.copyWith(isMutating: false);
      await load();
      return (ok: true, queuedOffline: result.queuedOffline, error: null);
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return (ok: false, queuedOffline: false, error: e.message);
    }
  }
}

final plannerProvider = StateNotifierProvider.autoDispose
    .family<PlannerNotifier, PlannerState, String>((ref, householdId) {
  return PlannerNotifier(
    householdId: householdId,
    plannerRepository: ref.watch(plannerRepositoryProvider),
    inventoryRepository: ref.watch(inventoryRepositoryProvider),
    syncController: ref.watch(syncControllerProvider.notifier),
    ref: ref,
  );
});
