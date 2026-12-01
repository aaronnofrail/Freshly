import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sync_service.dart';

class SyncController extends StateNotifier<SyncStateSnapshot> {
  SyncController({required SyncService syncService})
      : _syncService = syncService,
        super(const SyncStateSnapshot());

  final SyncService _syncService;
  String? _activeHouseholdId;

  Future<void> setHouseholdScope(String? householdId) async {
    _activeHouseholdId = householdId;
    await refreshQueueState();
  }

  Future<void> refreshQueueState() async {
    final snapshot = await _syncService.inspectQueue(
      householdId: _activeHouseholdId,
      isOnline: state.isOnline,
      isSyncing: state.isSyncing,
      lastError: state.lastError,
    );
    state = snapshot;
  }

  void markOffline([String? error]) {
    state = state.copyWith(
      isOnline: false,
      isSyncing: false,
      lastError: error,
    );
  }

  void markOnline() {
    state = state.copyWith(isOnline: true, clearError: true);
  }

  Future<SyncStateSnapshot> syncNow({String? householdId}) async {
    final scope = householdId ?? _activeHouseholdId;
    state = state.copyWith(isSyncing: true, clearError: true);
    final result = await _syncService.syncNow(householdId: scope);
    state = result;
    return result;
  }

  Future<void> retryOperation(String idempotencyKey) async {
    await _syncService.retryOperation(idempotencyKey);
    await refreshQueueState();
    await syncNow();
  }

  Future<void> dismissOperation(String idempotencyKey) async {
    await _syncService.dismissOperation(idempotencyKey);
    await refreshQueueState();
  }
}
