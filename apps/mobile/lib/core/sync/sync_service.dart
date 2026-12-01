import 'package:uuid/uuid.dart';

import '../models/enums.dart';
import '../models/feature_models.dart';
import '../models/household_models.dart';
import '../models/inventory_models.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import '../storage/freshly_database.dart';
import '../storage/token_storage.dart';

enum SyncConnectivityStatus {
  online,
  offline,
  syncing,
  pending,
  conflict,
  failed,
}

class SyncStateSnapshot {
  const SyncStateSnapshot({
    this.isOnline = true,
    this.isSyncing = false,
    this.pendingCount = 0,
    this.conflictCount = 0,
    this.failedCount = 0,
    this.lastSyncedAt,
    this.lastError,
    this.operations = const [],
  });

  final bool isOnline;
  final bool isSyncing;
  final int pendingCount;
  final int conflictCount;
  final int failedCount;
  final DateTime? lastSyncedAt;
  final String? lastError;
  final List<PendingOperation> operations;

  int get totalAttentionCount => pendingCount + conflictCount + failedCount;

  SyncConnectivityStatus get displayStatus {
    if (isSyncing) return SyncConnectivityStatus.syncing;
    if (conflictCount > 0) return SyncConnectivityStatus.conflict;
    if (failedCount > 0) return SyncConnectivityStatus.failed;
    if (!isOnline) return SyncConnectivityStatus.offline;
    if (pendingCount > 0) return SyncConnectivityStatus.pending;
    return SyncConnectivityStatus.online;
  }

  SyncStateSnapshot copyWith({
    bool? isOnline,
    bool? isSyncing,
    int? pendingCount,
    int? conflictCount,
    int? failedCount,
    DateTime? lastSyncedAt,
    String? lastError,
    bool clearError = false,
    List<PendingOperation>? operations,
  }) {
    return SyncStateSnapshot(
      isOnline: isOnline ?? this.isOnline,
      isSyncing: isSyncing ?? this.isSyncing,
      pendingCount: pendingCount ?? this.pendingCount,
      conflictCount: conflictCount ?? this.conflictCount,
      failedCount: failedCount ?? this.failedCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: clearError ? null : (lastError ?? this.lastError),
      operations: operations ?? this.operations,
    );
  }
}

/// Operation-based offline synchronization engine aligned with OpenAPI `/sync/*`.
class SyncService {
  SyncService({
    required FreshlyApiClient apiClient,
    required FreshlyDatabase database,
    required TokenStorage tokenStorage,
    Uuid? uuid,
  })  : _api = apiClient,
        _db = database,
        _tokenStorage = tokenStorage,
        _uuid = uuid ?? const Uuid();

  final FreshlyApiClient _api;
  final FreshlyDatabase _db;
  final TokenStorage _tokenStorage;
  final Uuid _uuid;

  bool _syncInProgress = false;

  Future<String> ensureDeviceIdentifier() async {
    final existing = await _tokenStorage.getDeviceIdentifier();
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    final generated = 'android-${_uuid.v4()}';
    await _tokenStorage.saveDeviceIdentifier(generated);
    return generated;
  }

  /// Registers this Android device with `/sync/devices` if not yet registered.
  Future<String> ensureSyncDeviceRegistered() async {
    final cachedId = await _tokenStorage.getSyncDeviceId();
    if (cachedId != null && cachedId.isNotEmpty) {
      return cachedId;
    }
    final identifier = await ensureDeviceIdentifier();
    final response = await _api.post<Map<String, dynamic>>(
      '/sync/devices',
      data: {
        'device_identifier': identifier,
        'platform': 'ANDROID',
        'app_version': '1.0.0',
      },
    );
    final body = response.data;
    final data = body?['data'] as Map<String, dynamic>?;
    if (data == null) {
      throw const ApiException(
        code: 'INVALID_SYNC_DEVICE_RESPONSE',
        message: 'Unexpected response while registering sync device.',
      );
    }
    final device = SyncDevice.fromJson(data);
    await _tokenStorage.saveSyncDeviceId(device.id);
    return device.id;
  }

  /// Queues a mutation locally in SQLite so it is durable across restarts.
  Future<PendingOperation> enqueueOperation({
    required String householdId,
    required SyncOperationType operationType,
    required String entityType,
    String? entityId,
    int? baseVersion,
    required Map<String, dynamic> payload,
    String? idempotencyKey,
  }) async {
    final now = DateTime.now().toUtc();
    final deviceId = await _tokenStorage.getSyncDeviceId() ??
        await ensureDeviceIdentifier();
    final key = idempotencyKey ?? _uuid.v4();
    final op = PendingOperation(
      idempotencyKey: key,
      householdId: householdId,
      deviceId: deviceId,
      operationType: operationType,
      entityType: entityType,
      entityId: entityId,
      baseVersion: baseVersion,
      clientTimestamp: now,
      payload: payload,
      status: SyncOperationStatus.pending,
      createdAt: now,
      updatedAt: now,
    );
    await _db.enqueueOperation(op);
    return op;
  }

  /// Loads current queue counts and operations from SQLite.
  Future<SyncStateSnapshot> inspectQueue({
    String? householdId,
    bool isOnline = true,
    bool isSyncing = false,
    String? lastError,
  }) async {
    final ops = await _db.getQueuedOperations(householdId: householdId);
    final pendingCount = ops
        .where(
          (o) =>
              o.status == SyncOperationStatus.pending ||
              o.status == SyncOperationStatus.syncing,
        )
        .length;
    final conflictCount =
        ops.where((o) => o.status == SyncOperationStatus.conflict).length;
    final failedCount =
        ops.where((o) => o.status == SyncOperationStatus.failed).length;
    final cursorScope = householdId ?? '_all';
    final lastSyncedAt = await _db.getLastSyncedAt(cursorScope);

    return SyncStateSnapshot(
      isOnline: isOnline,
      isSyncing: isSyncing,
      pendingCount: pendingCount,
      conflictCount: conflictCount,
      failedCount: failedCount,
      lastSyncedAt: lastSyncedAt,
      lastError: lastError,
      operations: ops,
    );
  }

  /// Pushes queued `PENDING` operations to `/sync/operations` and pulls `/sync/changes`.
  /// Never discards `CONFLICT` or `FAILED` operations.
  Future<SyncStateSnapshot> syncNow({String? householdId}) async {
    if (_syncInProgress) {
      return inspectQueue(householdId: householdId, isSyncing: true);
    }
    _syncInProgress = true;
    try {
      final pendingOps = await _db.getQueuedOperations(
        statuses: const [
          SyncOperationStatus.pending,
          SyncOperationStatus.syncing,
        ],
      );

      if (pendingOps.isNotEmpty) {
        final deviceId = await ensureSyncDeviceRegistered();
        final keys = pendingOps.map((o) => o.idempotencyKey).toList();
        await _db.markOperationsSyncing(keys);

        try {
          // Backend accepts 1..100 operations per batch.
          for (var i = 0; i < pendingOps.length; i += 100) {
            final chunk = pendingOps.sublist(
              i,
              i + 100 > pendingOps.length ? pendingOps.length : i + 100,
            );
            final response = await _api.post<Map<String, dynamic>>(
              '/sync/operations',
              data: {
                'device_id': deviceId,
                'operations': chunk.map((o) => o.toSyncApiInput()).toList(),
              },
            );
            final data = response.data?['data'] as Map<String, dynamic>?;
            if (data != null) {
              final batch = SyncBatchResult.fromJson(data);
              await _applyBatchResults(chunk, batch);
            }
          }
        } on ApiException catch (e) {
          // Network or server-level failure: revert SYNCING back to PENDING so nothing is lost.
          for (final op in pendingOps) {
            final current = await _db.getQueuedOperations(
              statuses: const [SyncOperationStatus.syncing],
            );
            if (current.any((c) => c.idempotencyKey == op.idempotencyKey)) {
              await _db.updateOperationStatus(
                idempotencyKey: op.idempotencyKey,
                status: SyncOperationStatus.pending,
                errorCode: e.code,
                errorMessage: e.message,
              );
            }
          }
          return inspectQueue(
            householdId: householdId,
            isOnline: !e.isNetworkError,
            lastError: e.message,
          );
        }
      }

      // Pull server-authoritative changes.
      await _pullChanges(householdId: householdId);

      return inspectQueue(
        householdId: householdId,
        isOnline: true,
      );
    } on ApiException catch (e) {
      return inspectQueue(
        householdId: householdId,
        isOnline: !e.isNetworkError,
        lastError: e.message,
      );
    } finally {
      _syncInProgress = false;
    }
  }

  Future<void> _applyBatchResults(
    List<PendingOperation> submitted,
    SyncBatchResult batch,
  ) async {
    final opByKey = <String, PendingOperation>{
      for (final op in submitted) op.idempotencyKey: op,
    };

    for (final result in batch.results) {
      final original = opByKey[result.idempotencyKey];
      if (result.status == SyncOperationStatus.synced) {
        // Apply server result to local cache before removing from active queue.
        await _reconcileSyncedOperation(original, result);
        await _db.deleteOperation(result.idempotencyKey);
      } else if (result.status == SyncOperationStatus.conflict) {
        await _db.updateOperationStatus(
          idempotencyKey: result.idempotencyKey,
          status: SyncOperationStatus.conflict,
          errorCode: result.errorCode ?? 'SYNC_CONFLICT',
          errorMessage: result.errorMessage ??
              'Server version changed before this offline change could sync.',
          serverResult: result.serverResult,
        );
      } else if (result.status == SyncOperationStatus.failed) {
        await _db.updateOperationStatus(
          idempotencyKey: result.idempotencyKey,
          status: SyncOperationStatus.failed,
          errorCode: result.errorCode ?? 'SYNC_FAILED',
          errorMessage:
              result.errorMessage ?? 'Operation failed during synchronization.',
          serverResult: result.serverResult,
          incrementRetry: true,
        );
      }
    }
  }

  Future<void> _reconcileSyncedOperation(
    PendingOperation? op,
    SyncOperationResult result,
  ) async {
    final serverResult = result.serverResult;
    if (serverResult != null) {
      if (serverResult['item'] is Map<String, dynamic>) {
        final item = InventoryItem.fromJson(
          serverResult['item'] as Map<String, dynamic>,
        );
        await _db.upsertInventoryItem(item);
        if (op?.entityId != null && op!.entityId != item.id) {
          await _db.deleteInventoryItemById(op.entityId!);
        }
      } else if (op?.entityType == 'inventory_item' &&
          serverResult['id'] is String &&
          serverResult['name'] is String) {
        final item = InventoryItem.fromJson(serverResult);
        await _db.upsertInventoryItem(item);
        if (op?.entityId != null && op!.entityId != item.id) {
          await _db.deleteInventoryItemById(op.entityId!);
        }
      }

      if (serverResult['transaction'] is Map<String, dynamic>) {
        final tx = InventoryTransaction.fromJson(
          serverResult['transaction'] as Map<String, dynamic>,
        );
        await _db.upsertInventoryTransaction(tx);
      }

      if (op?.entityType == 'storage_location' &&
          serverResult['id'] is String &&
          serverResult['storage_type'] is String) {
        final loc = StorageLocation.fromJson(serverResult);
        await _db.upsertStorageLocations([loc]);
      }
    }
  }

  Future<void> _pullChanges({String? householdId}) async {
    final scopeKey = householdId ?? '_all';
    final deviceId = await _tokenStorage.getSyncDeviceId();
    var cursor = await _db.getSyncCursor(scopeKey);
    var hasMore = true;
    var pageGuard = 0;

    while (hasMore && pageGuard < 20) {
      pageGuard += 1;
      final query = <String, dynamic>{
        'limit': 100,
        if (deviceId != null) 'device_id': deviceId,
        if (householdId != null) 'household_id': householdId,
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      };
      final response = await _api.get<Map<String, dynamic>>(
        '/sync/changes',
        queryParameters: query,
      );
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) break;
      final payload = SyncChangesPayload.fromJson(data);

      await _db.upsertHouseholds(payload.households);
      await _db.upsertStorageLocations(payload.storageLocations);
      await _db.upsertInventoryItems(payload.inventoryItems);
      await _db.upsertInventoryTransactions(payload.inventoryTransactions);
      await _db.upsertExpiryEvaluations(payload.expiryEvaluations);

      cursor = payload.nextCursor;
      hasMore = payload.hasMore;
      await _db.saveSyncCursor(
        scopeKey: scopeKey,
        cursor: payload.nextCursor,
        lastSyncedAt: payload.serverTime,
      );
    }
  }

  Future<void> retryOperation(String idempotencyKey) {
    return _db.retryOperation(idempotencyKey);
  }

  Future<void> dismissOperation(String idempotencyKey) {
    return _db.deleteOperation(idempotencyKey);
  }
}
