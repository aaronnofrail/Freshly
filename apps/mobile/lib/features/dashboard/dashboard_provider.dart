import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/feature_models.dart';
import '../../core/models/inventory_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/freshly_repositories.dart';
import '../../core/providers/core_providers.dart';
import '../../core/sync/sync_provider.dart';

class DashboardState {
  const DashboardState({
    this.priorities,
    this.recentItems = const [],
    this.recommendations = const [],
    this.unreadNotificationCount = 0,
    this.isLoading = false,
    this.fromCache = false,
    this.errorMessage,
  });

  final HouseholdExpiryPriorities? priorities;
  final List<InventoryItem> recentItems;
  final List<PlannerRecommendation> recommendations;
  final int unreadNotificationCount;
  final bool isLoading;
  final bool fromCache;
  final String? errorMessage;

  int get totalActiveItems {
    final s = priorities?.summary;
    if (s == null) return recentItems.length;
    return s.urgentAttention +
        s.consumeSoon +
        s.normal +
        s.unknown +
        s.unevaluated;
  }

  DashboardState copyWith({
    HouseholdExpiryPriorities? priorities,
    List<InventoryItem>? recentItems,
    List<PlannerRecommendation>? recommendations,
    int? unreadNotificationCount,
    bool? isLoading,
    bool? fromCache,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DashboardState(
      priorities: priorities ?? this.priorities,
      recentItems: recentItems ?? this.recentItems,
      recommendations: recommendations ?? this.recommendations,
      unreadNotificationCount:
          unreadNotificationCount ?? this.unreadNotificationCount,
      isLoading: isLoading ?? this.isLoading,
      fromCache: fromCache ?? this.fromCache,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class DashboardNotifier extends StateNotifier<DashboardState> {
  DashboardNotifier({
    required this.householdId,
    required InventoryRepository inventoryRepository,
    required PlannerRepository plannerRepository,
    required NotificationRepository notificationRepository,
    required SyncController syncController,
  })  : _inventoryRepo = inventoryRepository,
        _plannerRepo = plannerRepository,
        _notificationRepo = notificationRepository,
        _sync = syncController,
        super(const DashboardState()) {
    load();
  }

  final String householdId;
  final InventoryRepository _inventoryRepo;
  final PlannerRepository _plannerRepo;
  final NotificationRepository _notificationRepo;
  final SyncController _sync;

  Future<void> load() async {
    if (householdId.isEmpty) {
      state = const DashboardState();
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final prioritiesRes =
          await _inventoryRepo.getExpiryPriorities(householdId);
      final recentRes = await _inventoryRepo.listInventory(
        householdId,
        sort: 'created_at',
        order: 'desc',
        limit: 5,
      );

      var recommendations = state.recommendations;
      try {
        final plannerPayload = await _plannerRepo.getRecommendations(
          householdId,
          limit: 3,
        );
        recommendations = plannerPayload.recommendations;
      } on ApiException {
        // Planner preview is best-effort and unavailable when offline.
      }

      var unreadCount = state.unreadNotificationCount;
      try {
        final notifRes = await _notificationRepo.listNotifications(
          householdId: householdId,
          unreadOnly: true,
        );
        unreadCount = notifRes.items.where((n) => !n.isRead).length;
      } on ApiException {
        // Notification badge fetch is best-effort.
      }

      final isCached = prioritiesRes.fromCache || recentRes.fromCache;
      if (isCached) {
        _sync.markOffline();
      } else {
        _sync.markOnline();
      }
      await _sync.refreshQueueState();

      state = DashboardState(
        priorities: prioritiesRes.priorities,
        recentItems: recentRes.items.take(5).toList(),
        recommendations: recommendations,
        unreadNotificationCount: unreadCount,
        isLoading: false,
        fromCache: isCached,
      );
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    }
  }
}

final dashboardProvider = StateNotifierProvider.autoDispose
    .family<DashboardNotifier, DashboardState, String>(
  (ref, householdId) {
    return DashboardNotifier(
      householdId: householdId,
      inventoryRepository: ref.watch(inventoryRepositoryProvider),
      plannerRepository: ref.watch(plannerRepositoryProvider),
      notificationRepository: ref.watch(notificationRepositoryProvider),
      syncController: ref.watch(syncControllerProvider.notifier),
    );
  },
);
