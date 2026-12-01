import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/feature_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/freshly_repositories.dart';
import '../../core/providers/core_providers.dart';
import '../../core/sync/sync_provider.dart';
import '../households/household_provider.dart';

class NotificationsState {
  const NotificationsState({
    this.notifications = const [],
    this.preferences,
    this.unreadOnly = false,
    this.scopeToActiveHousehold = true,
    this.isLoading = false,
    this.isMutating = false,
    this.fromCache = false,
    this.errorMessage,
  });

  final List<AppNotification> notifications;
  final NotificationPreferences? preferences;
  final bool unreadOnly;
  final bool scopeToActiveHousehold;
  final bool isLoading;
  final bool isMutating;
  final bool fromCache;
  final String? errorMessage;

  int get unreadCount => notifications.where((n) => !n.isRead).length;

  NotificationsState copyWith({
    List<AppNotification>? notifications,
    NotificationPreferences? preferences,
    bool? unreadOnly,
    bool? scopeToActiveHousehold,
    bool? isLoading,
    bool? isMutating,
    bool? fromCache,
    String? errorMessage,
    bool clearError = false,
  }) {
    return NotificationsState(
      notifications: notifications ?? this.notifications,
      preferences: preferences ?? this.preferences,
      unreadOnly: unreadOnly ?? this.unreadOnly,
      scopeToActiveHousehold:
          scopeToActiveHousehold ?? this.scopeToActiveHousehold,
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      fromCache: fromCache ?? this.fromCache,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class NotificationsNotifier extends StateNotifier<NotificationsState> {
  NotificationsNotifier({
    required this.activeHouseholdId,
    required NotificationRepository repository,
    required SyncController syncController,
  })  : _repo = repository,
        _sync = syncController,
        super(const NotificationsState()) {
    load();
  }

  final String? activeHouseholdId;
  final NotificationRepository _repo;
  final SyncController _sync;

  String? get _scopedHouseholdId =>
      state.scopeToActiveHousehold ? activeHouseholdId : null;

  Future<void> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final listRes = await _repo.listNotifications(
        householdId: _scopedHouseholdId,
        unreadOnly: state.unreadOnly,
      );
      var prefs = state.preferences;
      try {
        prefs = await _repo.getPreferences();
      } on ApiException {
        // Preferences are best-effort if offline.
      }

      if (listRes.fromCache) {
        _sync.markOffline();
      } else {
        _sync.markOnline();
      }

      state = state.copyWith(
        notifications: listRes.items,
        preferences: prefs,
        isLoading: false,
        fromCache: listRes.fromCache,
      );
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    }
  }

  Future<void> setUnreadOnly(bool unreadOnly) async {
    state = state.copyWith(unreadOnly: unreadOnly);
    await load();
  }

  Future<void> setScopeToActiveHousehold(bool scoped) async {
    state = state.copyWith(scopeToActiveHousehold: scoped);
    await load();
  }

  Future<bool> markRead(String notificationId) async {
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      final updated = await _repo.markRead(notificationId);
      final nextList = state.notifications
          .map((n) => n.id == notificationId ? updated : n)
          .where((n) => !state.unreadOnly || !n.isRead)
          .toList();
      state = state.copyWith(notifications: nextList, isMutating: false);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    }
  }

  Future<int?> markAllRead() async {
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      final count = await _repo.markAllRead(householdId: _scopedHouseholdId);
      final now = DateTime.now().toUtc();
      final nextList = state.unreadOnly
          ? const <AppNotification>[]
          : state.notifications
              .map((n) => n.isRead ? n : n.copyWith(readAt: now))
              .toList();
      state = state.copyWith(notifications: nextList, isMutating: false);
      return count;
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return null;
    }
  }

  Future<void> loadPreferences() async {
    try {
      final prefs = await _repo.getPreferences();
      state = state.copyWith(preferences: prefs, clearError: true);
    } on ApiException catch (e) {
      state = state.copyWith(errorMessage: e.message);
    }
  }

  Future<bool> updatePreferences(NotificationPreferences next) async {
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      final updated = await _repo.updatePreferences(next);
      state = state.copyWith(preferences: updated, isMutating: false);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    }
  }
}

final notificationsProvider = StateNotifierProvider.autoDispose<
    NotificationsNotifier, NotificationsState>((ref) {
  final activeHouseholdId =
      ref.watch(householdProvider.select((s) => s.activeHouseholdId));
  return NotificationsNotifier(
    activeHouseholdId: activeHouseholdId,
    repository: ref.watch(notificationRepositoryProvider),
    syncController: ref.watch(syncControllerProvider.notifier),
  );
});
