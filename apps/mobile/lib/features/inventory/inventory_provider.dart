import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/enums.dart';
import '../../core/models/inventory_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/freshly_repositories.dart';
import '../../core/providers/core_providers.dart';
import '../../core/sync/sync_provider.dart';
import '../auth/auth_provider.dart';
import '../households/household_provider.dart';

class InventoryFilterState {
  const InventoryFilterState({
    this.search = '',
    this.categoryId,
    this.storageLocationId,
    this.priority,
    this.status = InventoryStatus.active,
    this.sort = 'created_at',
    this.order = 'desc',
  });

  final String search;
  final String? categoryId;
  final String? storageLocationId;
  final ExpiryPriority? priority;
  final InventoryStatus? status;
  final String sort;
  final String order;

  bool get hasActiveFilters =>
      search.trim().isNotEmpty ||
      categoryId != null ||
      storageLocationId != null ||
      priority != null ||
      status != InventoryStatus.active;

  InventoryFilterState copyWith({
    String? search,
    String? categoryId,
    bool clearCategory = false,
    String? storageLocationId,
    bool clearStorageLocation = false,
    ExpiryPriority? priority,
    bool clearPriority = false,
    InventoryStatus? status,
    bool clearStatus = false,
    String? sort,
    String? order,
  }) {
    return InventoryFilterState(
      search: search ?? this.search,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      storageLocationId: clearStorageLocation
          ? null
          : (storageLocationId ?? this.storageLocationId),
      priority: clearPriority ? null : (priority ?? this.priority),
      status: clearStatus ? null : (status ?? this.status),
      sort: sort ?? this.sort,
      order: order ?? this.order,
    );
  }
}

class InventoryListState {
  const InventoryListState({
    this.items = const [],
    this.filter = const InventoryFilterState(),
    this.isLoading = false,
    this.fromCache = false,
    this.errorMessage,
  });

  final List<InventoryItem> items;
  final InventoryFilterState filter;
  final bool isLoading;
  final bool fromCache;
  final String? errorMessage;

  InventoryListState copyWith({
    List<InventoryItem>? items,
    InventoryFilterState? filter,
    bool? isLoading,
    bool? fromCache,
    String? errorMessage,
    bool clearError = false,
  }) {
    return InventoryListState(
      items: items ?? this.items,
      filter: filter ?? this.filter,
      isLoading: isLoading ?? this.isLoading,
      fromCache: fromCache ?? this.fromCache,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class InventoryListNotifier extends StateNotifier<InventoryListState> {
  InventoryListNotifier({
    required this.householdId,
    required InventoryRepository repository,
    required SyncController syncController,
  })  : _repo = repository,
        _sync = syncController,
        super(const InventoryListState()) {
    load();
  }

  final String householdId;
  final InventoryRepository _repo;
  final SyncController _sync;

  Future<void> load() async {
    if (householdId.isEmpty) {
      state = const InventoryListState(items: [], isLoading: false);
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final f = state.filter;
      final res = await _repo.listInventory(
        householdId,
        search: f.search.trim().isEmpty ? null : f.search.trim(),
        categoryId: f.categoryId,
        storageLocationId: f.storageLocationId,
        priority: f.priority,
        status: f.status,
        sort: f.sort,
        order: f.order,
      );
      if (res.fromCache) {
        _sync.markOffline();
      } else {
        _sync.markOnline();
      }
      await _sync.refreshQueueState();
      state = state.copyWith(
        items: res.items,
        isLoading: false,
        fromCache: res.fromCache,
      );
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    }
  }

  Future<void> updateFilter(InventoryFilterState nextFilter) async {
    state = state.copyWith(filter: nextFilter);
    await load();
  }

  Future<void> resetFilters() async {
    state = state.copyWith(filter: const InventoryFilterState());
    await load();
  }
}

final inventoryListProvider = StateNotifierProvider.autoDispose
    .family<InventoryListNotifier, InventoryListState, String>(
  (ref, householdId) {
    return InventoryListNotifier(
      householdId: householdId,
      repository: ref.watch(inventoryRepositoryProvider),
      syncController: ref.watch(syncControllerProvider.notifier),
    );
  },
);

class InventoryDetailState {
  const InventoryDetailState({
    this.item,
    this.transactions = const [],
    this.evaluations = const [],
    this.isLoading = false,
    this.isMutating = false,
    this.fromCache = false,
    this.errorMessage,
  });

  final InventoryItem? item;
  final List<InventoryTransaction> transactions;
  final List<ExpiryEvaluation> evaluations;
  final bool isLoading;
  final bool isMutating;
  final bool fromCache;
  final String? errorMessage;

  InventoryDetailState copyWith({
    InventoryItem? item,
    List<InventoryTransaction>? transactions,
    List<ExpiryEvaluation>? evaluations,
    bool? isLoading,
    bool? isMutating,
    bool? fromCache,
    String? errorMessage,
    bool clearError = false,
  }) {
    return InventoryDetailState(
      item: item ?? this.item,
      transactions: transactions ?? this.transactions,
      evaluations: evaluations ?? this.evaluations,
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      fromCache: fromCache ?? this.fromCache,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class InventoryDetailNotifier extends StateNotifier<InventoryDetailState> {
  InventoryDetailNotifier({
    required this.itemId,
    required InventoryRepository repository,
    required SyncController syncController,
    required Ref ref,
  })  : _repo = repository,
        _sync = syncController,
        _ref = ref,
        super(const InventoryDetailState()) {
    load();
  }

  final String itemId;
  final InventoryRepository _repo;
  final SyncController _sync;
  final Ref _ref;

  String get _actorUserId => _ref.read(authProvider).user?.id ?? '';

  Future<void> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final itemRes = await _repo.getInventoryItem(itemId);
      final txs = await _repo.listItemTransactions(itemId);
      final evals = await _repo.listExpiryEvaluations(itemId);
      if (itemRes.fromCache) {
        _sync.markOffline();
      } else {
        _sync.markOnline();
      }
      state = InventoryDetailState(
        item: itemRes.item,
        transactions: txs,
        evaluations: evals,
        isLoading: false,
        fromCache: itemRes.fromCache,
      );
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    }
  }

  Future<({bool ok, bool queuedOffline, String? error})> recordConsumption({
    required double quantity,
    String? notes,
  }) async {
    final current = state.item;
    if (current == null) {
      return (ok: false, queuedOffline: false, error: 'Item not loaded.');
    }
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      final result = await _repo.recordConsumption(
        item: current,
        actorUserId: _actorUserId,
        quantity: quantity,
        notes: notes,
      );
      await _afterMutation(current.householdId, result.queuedOffline);
      await load();
      return (ok: true, queuedOffline: result.queuedOffline, error: null);
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return (ok: false, queuedOffline: false, error: e.message);
    }
  }

  Future<({bool ok, bool queuedOffline, String? error})> recordWaste({
    required double quantity,
    required WasteReason reason,
    String? notes,
  }) async {
    final current = state.item;
    if (current == null) {
      return (ok: false, queuedOffline: false, error: 'Item not loaded.');
    }
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      final result = await _repo.recordWaste(
        item: current,
        actorUserId: _actorUserId,
        quantity: quantity,
        reason: reason,
        notes: notes,
      );
      await _afterMutation(current.householdId, result.queuedOffline);
      await load();
      return (ok: true, queuedOffline: result.queuedOffline, error: null);
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return (ok: false, queuedOffline: false, error: e.message);
    }
  }

  Future<({bool ok, bool queuedOffline, String? error})> adjustStock({
    required TransactionType transactionType,
    required double quantityDelta,
    String? reason,
    String? notes,
  }) async {
    final current = state.item;
    if (current == null) {
      return (ok: false, queuedOffline: false, error: 'Item not loaded.');
    }
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      final result = await _repo.adjustStock(
        item: current,
        actorUserId: _actorUserId,
        transactionType: transactionType,
        quantityDelta: quantityDelta,
        reason: reason,
        notes: notes,
      );
      await _afterMutation(current.householdId, result.queuedOffline);
      await load();
      return (ok: true, queuedOffline: result.queuedOffline, error: null);
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return (ok: false, queuedOffline: false, error: e.message);
    }
  }

  Future<({bool ok, bool queuedOffline, String? error})> archive() async {
    final current = state.item;
    if (current == null) {
      return (ok: false, queuedOffline: false, error: 'Item not loaded.');
    }
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      final result = await _repo.archiveItem(current);
      await _afterMutation(current.householdId, result.queuedOffline);
      await load();
      return (ok: true, queuedOffline: result.queuedOffline, error: null);
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return (ok: false, queuedOffline: false, error: e.message);
    }
  }

  Future<({bool ok, bool queuedOffline, String? error})> restore() async {
    final current = state.item;
    if (current == null) {
      return (ok: false, queuedOffline: false, error: 'Item not loaded.');
    }
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      final result = await _repo.restoreItem(current);
      await _afterMutation(current.householdId, result.queuedOffline);
      await load();
      return (ok: true, queuedOffline: result.queuedOffline, error: null);
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return (ok: false, queuedOffline: false, error: e.message);
    }
  }

  Future<bool> triggerEvaluation() async {
    final current = state.item;
    if (current == null) return false;
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      await _repo.triggerExpiryEvaluation(current.id);
      await load();
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    }
  }

  Future<void> _afterMutation(String householdId, bool queuedOffline) async {
    if (queuedOffline) {
      _sync.markOffline();
    } else {
      _sync.markOnline();
    }
    await _sync.refreshQueueState();
    final activeId = _ref.read(householdProvider).activeHouseholdId;
    if (activeId == householdId) {
      _ref.invalidate(inventoryListProvider(householdId));
    }
  }
}

final inventoryDetailProvider = StateNotifierProvider.autoDispose
    .family<InventoryDetailNotifier, InventoryDetailState, String>(
  (ref, itemId) {
    return InventoryDetailNotifier(
      itemId: itemId,
      repository: ref.watch(inventoryRepositoryProvider),
      syncController: ref.watch(syncControllerProvider.notifier),
      ref: ref,
    );
  },
);
