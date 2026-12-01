import 'dart:io';

import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../models/auth_models.dart';
import '../models/enums.dart';
import '../models/feature_models.dart';
import '../models/household_models.dart';
import '../models/inventory_models.dart';
import '../storage/freshly_database.dart';
import '../sync/sync_service.dart';
import 'api_client.dart';
import 'api_exception.dart';

/// Auth & User API repository aligned with `openapi.yaml`.
class AuthRepository {
  AuthRepository(this._api);

  final FreshlyApiClient _api;

  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'email': email.trim(), 'password': password},
    );
    return AuthResponse.fromJson(_unwrapDataMap(res.data));
  }

  Future<AuthResponse> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/register',
      data: {
        'email': email.trim(),
        'password': password,
        'display_name': displayName.trim(),
      },
    );
    return AuthResponse.fromJson(_unwrapDataMap(res.data));
  }

  Future<AuthResponse> loginWithGoogle({required String idToken}) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/google',
      data: {'id_token': idToken.trim()},
    );
    return AuthResponse.fromJson(_unwrapDataMap(res.data));
  }

  Future<void> logout({String? refreshToken, bool revokeAll = false}) async {
    await _api.post<dynamic>(
      '/auth/logout',
      data: {
        if (refreshToken != null) 'refresh_token': refreshToken,
        'revoke_all': revokeAll,
      },
    );
  }

  Future<User> getMe() async {
    final res = await _api.get<Map<String, dynamic>>('/auth/me');
    return User.fromJson(_unwrapDataMap(res.data));
  }

  Future<User> updateProfile({
    String? displayName,
    String? avatarUrl,
  }) async {
    final res = await _api.patch<Map<String, dynamic>>(
      '/users/me',
      data: {
        if (displayName != null) 'display_name': displayName.trim(),
        if (avatarUrl != null) 'avatar_url': avatarUrl,
      },
    );
    return User.fromJson(_unwrapDataMap(res.data));
  }

  Future<void> deleteAccount({String? password, String? reason}) async {
    await _api.delete<dynamic>(
      '/users/me',
      data: {
        if (password != null && password.isNotEmpty) 'password': password,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      },
    );
  }

  Future<String> verifyEmail({required String token}) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/verify-email',
      data: {'token': token.trim()},
    );
    return _unwrapDataMap(res.data)['message'] as String? ??
        'Email verified successfully.';
  }

  Future<String> forgotPassword({required String email}) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/forgot-password',
      data: {'email': email.trim()},
    );
    return _unwrapDataMap(res.data)['message'] as String? ??
        'If an account exists for that email, password reset instructions have been sent.';
  }

  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/reset-password',
      data: {'token': token.trim(), 'new_password': newPassword},
    );
    return _unwrapDataMap(res.data)['message'] as String? ??
        'Password updated. Please sign in with your new password.';
  }
}

/// Household & Membership repository with SQLite offline cache.
class HouseholdRepository {
  HouseholdRepository(this._api, this._db);

  final FreshlyApiClient _api;
  final FreshlyDatabase _db;

  Future<({List<Household> households, bool fromCache})> listHouseholds({
    HouseholdStatus? status,
  }) async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '/households',
        queryParameters: {
          'limit': 50,
          if (status != null) 'status': status.apiValue,
        },
      );
      final list = _unwrapDataList(res.data).map(Household.fromJson).toList();
      await _db.replaceHouseholds(list);
      return (households: list, fromCache: false);
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await _db.getHouseholds();
        return (households: cached, fromCache: true);
      }
      rethrow;
    }
  }

  Future<Household> createHousehold({
    required String name,
    String timezone = 'UTC',
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/households',
      data: {'name': name.trim(), 'timezone': timezone},
    );
    final household = Household.fromJson(_unwrapDataMap(res.data));
    await _db.upsertHouseholds([household]);
    return household;
  }

  Future<Household> getHousehold(String id) async {
    try {
      final res = await _api.get<Map<String, dynamic>>('/households/$id');
      final household = Household.fromJson(_unwrapDataMap(res.data));
      await _db.upsertHouseholds([household]);
      return household;
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await _db.getHouseholds();
        final match = cached.where((h) => h.id == id).toList();
        if (match.isNotEmpty) return match.first;
      }
      rethrow;
    }
  }

  Future<Household> updateHousehold(
    String id, {
    String? name,
    String? timezone,
  }) async {
    final res = await _api.patch<Map<String, dynamic>>(
      '/households/$id',
      data: {
        if (name != null) 'name': name.trim(),
        if (timezone != null) 'timezone': timezone,
      },
    );
    final updated = Household.fromJson(_unwrapDataMap(res.data));
    await _db.upsertHouseholds([updated]);
    return updated;
  }

  Future<List<HouseholdMember>> listMembers(String householdId) async {
    final res = await _api.get<Map<String, dynamic>>(
      '/households/$householdId/members',
      queryParameters: {'limit': 100},
    );
    return _unwrapDataList(res.data).map(HouseholdMember.fromJson).toList();
  }

  Future<HouseholdMember> updateMemberRole({
    required String householdId,
    required String userId,
    required HouseholdRole role,
  }) async {
    final res = await _api.patch<Map<String, dynamic>>(
      '/households/$householdId/members/$userId',
      data: {'role': role.apiValue},
    );
    return HouseholdMember.fromJson(_unwrapDataMap(res.data));
  }

  Future<void> removeMember({
    required String householdId,
    required String userId,
  }) async {
    await _api.delete<dynamic>('/households/$householdId/members/$userId');
  }

  Future<Household> transferOwnership({
    required String householdId,
    required String newOwnerUserId,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/households/$householdId/transfer-ownership',
      data: {'new_owner_user_id': newOwnerUserId},
    );
    final updated = Household.fromJson(_unwrapDataMap(res.data));
    await _db.upsertHouseholds([updated]);
    return updated;
  }

  Future<Household> archiveHousehold(String householdId) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/households/$householdId/archive',
    );
    final updated = Household.fromJson(_unwrapDataMap(res.data));
    await _db.upsertHouseholds([updated]);
    return updated;
  }

  Future<List<HouseholdInvitation>> listInvitations(String householdId) async {
    final res = await _api.get<Map<String, dynamic>>(
      '/households/$householdId/invitations',
      queryParameters: {'limit': 50},
    );
    return _unwrapDataList(res.data).map(HouseholdInvitation.fromJson).toList();
  }

  Future<HouseholdInvitation> createInvitation({
    required String householdId,
    required String invitedEmail,
    HouseholdRole role = HouseholdRole.member,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/households/$householdId/invitations',
      data: {
        'invited_email': invitedEmail.trim(),
        'role': role.apiValue,
      },
    );
    return HouseholdInvitation.fromJson(_unwrapDataMap(res.data));
  }

  Future<void> revokeInvitation({
    required String householdId,
    required String invitationId,
  }) async {
    await _api.delete<dynamic>(
      '/households/$householdId/invitations/$invitationId',
    );
  }

  Future<HouseholdMember> acceptInvitation(String token) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/invitations/${token.trim()}/accept',
    );
    return HouseholdMember.fromJson(_unwrapDataMap(res.data));
  }

  Future<HouseholdInvitation> rejectInvitation(String token) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/invitations/${token.trim()}/reject',
    );
    return HouseholdInvitation.fromJson(_unwrapDataMap(res.data));
  }
}

/// Catalog & Storage Locations repository with SQLite caching.
class CatalogRepository {
  CatalogRepository(this._api, this._db);

  final FreshlyApiClient _api;
  final FreshlyDatabase _db;

  Future<List<FoodCategory>> listCategories() async {
    try {
      final res = await _api.get<Map<String, dynamic>>('/food-categories');
      final list =
          _unwrapDataList(res.data).map(FoodCategory.fromJson).toList();
      await _db.upsertFoodCategories(list);
      return list;
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        return _db.getFoodCategories();
      }
      rethrow;
    }
  }

  Future<List<MeasurementUnit>> listUnits() async {
    try {
      final res = await _api.get<Map<String, dynamic>>('/measurement-units');
      final list =
          _unwrapDataList(res.data).map(MeasurementUnit.fromJson).toList();
      await _db.upsertMeasurementUnits(list);
      return list;
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        return _db.getMeasurementUnits();
      }
      rethrow;
    }
  }

  Future<List<StorageLocation>> listStorageLocations(
    String householdId,
  ) async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '/households/$householdId/storage-locations',
      );
      final list =
          _unwrapDataList(res.data).map(StorageLocation.fromJson).toList();
      await _db.upsertStorageLocations(list);
      return list;
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        return _db.getStorageLocations(householdId);
      }
      rethrow;
    }
  }

  Future<StorageLocation> createStorageLocation({
    required String householdId,
    required String name,
    required StorageLocationType storageType,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/households/$householdId/storage-locations',
      data: {'name': name.trim(), 'storage_type': storageType.apiValue},
    );
    final created = StorageLocation.fromJson(_unwrapDataMap(res.data));
    await _db.upsertStorageLocations([created]);
    return created;
  }
}

/// Inventory, Transactions & Expiry Intelligence repository with offline-first read/write support.
class InventoryRepository {
  InventoryRepository(
    this._api,
    this._db,
    this._syncService, {
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  final FreshlyApiClient _api;
  final FreshlyDatabase _db;
  final SyncService _syncService;
  final Uuid _uuid;

  Future<({List<InventoryItem> items, bool fromCache})> listInventory(
    String householdId, {
    String? search,
    String? categoryId,
    String? storageLocationId,
    ExpiryPriority? priority,
    InventoryStatus? status,
    String sort = 'created_at',
    String order = 'desc',
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '/households/$householdId/inventory',
        queryParameters: {
          'page': page,
          'limit': limit,
          'sort': sort,
          'order': order,
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          if (categoryId != null && categoryId.isNotEmpty)
            'category_id': categoryId,
          if (storageLocationId != null && storageLocationId.isNotEmpty)
            'storage_location_id': storageLocationId,
          if (priority != null) 'priority': priority.apiValue,
          if (status != null) 'status': status.apiValue,
        },
      );
      final list =
          _unwrapDataList(res.data).map(InventoryItem.fromJson).toList();
      if (page == 1 &&
          (search == null || search.isEmpty) &&
          categoryId == null &&
          storageLocationId == null &&
          priority == null &&
          status == null) {
        await _db.replaceHouseholdInventory(householdId, list);
      } else {
        await _db.upsertInventoryItems(list);
      }
      // Include any local-only offline items when viewing unfiltered/matching items.
      final cached = await _db.getInventoryItems(
        householdId,
        search: search,
        categoryId: categoryId,
        storageLocationId: storageLocationId,
        priority: priority,
        status: status,
      );
      final localOnly = cached.where((item) => item.isLocalOnly).toList();
      final merged = [...localOnly, ...list];
      return (items: merged, fromCache: false);
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await _db.getInventoryItems(
          householdId,
          search: search,
          categoryId: categoryId,
          storageLocationId: storageLocationId,
          priority: priority,
          status: status,
        );
        return (items: cached, fromCache: true);
      }
      rethrow;
    }
  }

  Future<({InventoryItem item, bool fromCache})> getInventoryItem(
    String itemId,
  ) async {
    try {
      final res = await _api.get<Map<String, dynamic>>('/inventory/$itemId');
      final item = InventoryItem.fromJson(_unwrapDataMap(res.data));
      await _db.upsertInventoryItem(item);
      if (item.latestEvaluation != null) {
        await _db.upsertExpiryEvaluations([item.latestEvaluation!]);
      }
      return (item: item, fromCache: false);
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await _db.getInventoryItemById(itemId);
        if (cached != null) {
          return (item: cached, fromCache: true);
        }
      }
      rethrow;
    }
  }

  /// Creates an inventory item online, or queues `CREATE_INVENTORY` offline.
  Future<({InventoryItem item, bool queuedOffline})> createInventoryItem({
    required String householdId,
    required String actorUserId,
    required String name,
    required String categoryId,
    String? categoryName,
    required double quantity,
    required String unit,
    String? foodProductId,
    String? storageLocationId,
    String? storageLocationName,
    StorageCondition storageCondition = StorageCondition.unknown,
    String? purchaseDate,
    String? packageDate,
    PackageDateType packageDateType = PackageDateType.unknown,
    DateTime? openedAt,
    String? notes,
  }) async {
    final idempotencyKey = _uuid.v4();
    final payload = <String, dynamic>{
      if (foodProductId != null) 'food_product_id': foodProductId,
      'name': name.trim(),
      'category_id': categoryId,
      'quantity': quantity,
      'unit': unit,
      if (storageLocationId != null) 'storage_location_id': storageLocationId,
      'storage_condition': storageCondition.apiValue,
      if (purchaseDate != null) 'purchase_date': purchaseDate,
      if (packageDate != null) 'package_date': packageDate,
      'package_date_type': packageDateType.apiValue,
      if (openedAt != null) 'opened_at': openedAt.toUtc().toIso8601String(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      'idempotency_key': idempotencyKey,
    };

    try {
      final res = await _api.post<Map<String, dynamic>>(
        '/households/$householdId/inventory',
        data: payload,
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
      );
      final created = InventoryItem.fromJson(_unwrapDataMap(res.data));
      await _db.upsertInventoryItem(created);
      return (item: created, queuedOffline: false);
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;

      final now = DateTime.now().toUtc();
      final localId = _uuid.v4();
      final localItem = InventoryItem(
        id: localId,
        householdId: householdId,
        foodProductId: foodProductId,
        name: name.trim(),
        categoryId: categoryId,
        categoryName: categoryName,
        quantity: quantity,
        unit: unit,
        storageLocationId: storageLocationId,
        storageLocationName: storageLocationName,
        storageCondition: storageCondition,
        purchaseDate: purchaseDate,
        packageDate: packageDate,
        packageDateType: packageDateType,
        openedAt: openedAt,
        notes: notes?.trim(),
        status: InventoryStatus.active,
        // Expiry priority is evaluated server-side; offline creations start UNKNOWN.
        priority: ExpiryPriority.unknown,
        version: 1,
        createdBy: actorUserId,
        createdAt: now,
        updatedAt: now,
        isLocalOnly: true,
      );

      await _db.upsertInventoryItem(localItem);
      await _db.upsertInventoryTransaction(
        InventoryTransaction(
          id: _uuid.v4(),
          householdId: householdId,
          inventoryItemId: localId,
          itemName: localItem.name,
          transactionType: TransactionType.initialStock,
          quantityDelta: quantity,
          quantityBefore: 0,
          quantityAfter: quantity,
          unit: unit,
          notes: 'Queued offline — awaiting synchronization.',
          actorUserId: actorUserId,
          idempotencyKey: idempotencyKey,
          occurredAt: now,
          createdAt: now,
        ),
      );
      await _syncService.enqueueOperation(
        householdId: householdId,
        operationType: SyncOperationType.createInventory,
        entityType: 'inventory_item',
        entityId: localId,
        payload: payload,
        idempotencyKey: idempotencyKey,
      );
      return (item: localItem, queuedOffline: true);
    }
  }

  /// Updates item metadata/dates/storage online, or queues `UPDATE_INVENTORY` offline.
  Future<({InventoryItem item, bool queuedOffline})> updateInventoryItem({
    required InventoryItem current,
    required String name,
    required String categoryId,
    String? categoryName,
    String? storageLocationId,
    String? storageLocationName,
    StorageCondition storageCondition = StorageCondition.unknown,
    String? purchaseDate,
    String? packageDate,
    PackageDateType packageDateType = PackageDateType.unknown,
    DateTime? openedAt,
    String? notes,
  }) async {
    final payload = <String, dynamic>{
      'expected_version': current.version,
      'name': name.trim(),
      'category_id': categoryId,
      'storage_location_id': storageLocationId,
      'storage_condition': storageCondition.apiValue,
      'purchase_date': purchaseDate,
      'package_date': packageDate,
      'package_date_type': packageDateType.apiValue,
      'opened_at': openedAt?.toUtc().toIso8601String(),
      'notes': notes?.trim().isNotEmpty == true ? notes!.trim() : null,
    };

    try {
      final res = await _api.patch<Map<String, dynamic>>(
        '/inventory/${current.id}',
        data: payload,
      );
      final updated = InventoryItem.fromJson(_unwrapDataMap(res.data));
      await _db.upsertInventoryItem(updated);
      return (item: updated, queuedOffline: false);
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;

      final optimistic = current.copyWith(
        name: name.trim(),
        categoryId: categoryId,
        categoryName: categoryName ?? current.categoryName,
        storageLocationId: storageLocationId,
        storageLocationName: storageLocationName,
        storageCondition: storageCondition,
        purchaseDate: purchaseDate,
        packageDate: packageDate,
        packageDateType: packageDateType,
        openedAt: openedAt,
        notes: notes?.trim(),
        updatedAt: DateTime.now().toUtc(),
      );
      await _db.upsertInventoryItem(optimistic);
      await _syncService.enqueueOperation(
        householdId: current.householdId,
        operationType: SyncOperationType.updateInventory,
        entityType: 'inventory_item',
        entityId: current.id,
        baseVersion: current.version,
        payload: payload,
      );
      return (item: optimistic, queuedOffline: true);
    }
  }

  Future<({bool queuedOffline})> archiveItem(InventoryItem item) async {
    try {
      await _api.delete<dynamic>('/inventory/${item.id}');
      await _db.upsertInventoryItem(
        item.copyWith(
          status: InventoryStatus.archived,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
      return (queuedOffline: false);
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;
      await _db.upsertInventoryItem(
        item.copyWith(
          status: InventoryStatus.archived,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
      await _syncService.enqueueOperation(
        householdId: item.householdId,
        operationType: SyncOperationType.archiveInventory,
        entityType: 'inventory_item',
        entityId: item.id,
        baseVersion: item.version,
        payload: const {},
      );
      return (queuedOffline: true);
    }
  }

  Future<({InventoryItem item, bool queuedOffline})> restoreItem(
    InventoryItem item,
  ) async {
    try {
      final res = await _api.post<Map<String, dynamic>>(
        '/inventory/${item.id}/restore',
      );
      final restored = InventoryItem.fromJson(_unwrapDataMap(res.data));
      await _db.upsertInventoryItem(restored);
      return (item: restored, queuedOffline: false);
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;
      final restoredStatus = item.quantity > 0
          ? InventoryStatus.active
          : InventoryStatus.depleted;
      final optimistic = item.copyWith(
        status: restoredStatus,
        updatedAt: DateTime.now().toUtc(),
      );
      await _db.upsertInventoryItem(optimistic);
      await _syncService.enqueueOperation(
        householdId: item.householdId,
        operationType: SyncOperationType.restoreInventory,
        entityType: 'inventory_item',
        entityId: item.id,
        baseVersion: item.version,
        payload: const {},
      );
      return (item: optimistic, queuedOffline: true);
    }
  }

  /// Records consumption (`POST /inventory/{id}/consumption-records`) or queues offline.
  Future<({InventoryItem item, bool queuedOffline})> recordConsumption({
    required InventoryItem item,
    required String actorUserId,
    required double quantity,
    String? notes,
  }) async {
    final idempotencyKey = _uuid.v4();
    final now = DateTime.now().toUtc();
    final payload = <String, dynamic>{
      'quantity': quantity,
      'unit': item.unit,
      'consumed_at': now.toIso8601String(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      'expected_version': item.version,
      'idempotency_key': idempotencyKey,
    };

    try {
      final res = await _api.post<Map<String, dynamic>>(
        '/inventory/${item.id}/consumption-records',
        data: payload,
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
      );
      final result = StockMutationResult.fromJson(_unwrapDataMap(res.data));
      await _db.upsertInventoryItem(result.item);
      await _db.upsertInventoryTransaction(result.transaction);
      return (item: result.item, queuedOffline: false);
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;

      final after = (item.quantity - quantity).clamp(0.0, double.infinity);
      final updated = item.copyWith(
        quantity: after,
        status: after == 0 ? InventoryStatus.depleted : item.status,
        updatedAt: now,
      );
      await _db.upsertInventoryItem(updated);
      await _db.upsertInventoryTransaction(
        InventoryTransaction(
          id: _uuid.v4(),
          householdId: item.householdId,
          inventoryItemId: item.id,
          itemName: item.name,
          transactionType: TransactionType.consumed,
          quantityDelta: -quantity,
          quantityBefore: item.quantity,
          quantityAfter: after,
          unit: item.unit,
          notes: notes?.trim(),
          actorUserId: actorUserId,
          idempotencyKey: idempotencyKey,
          occurredAt: now,
          createdAt: now,
        ),
      );
      await _syncService.enqueueOperation(
        householdId: item.householdId,
        operationType: SyncOperationType.recordConsumption,
        entityType: 'inventory_item',
        entityId: item.id,
        baseVersion: item.version,
        payload: payload,
        idempotencyKey: idempotencyKey,
      );
      return (item: updated, queuedOffline: true);
    }
  }

  /// Records waste (`POST /inventory/{id}/waste-records`) or queues offline.
  Future<({InventoryItem item, bool queuedOffline})> recordWaste({
    required InventoryItem item,
    required String actorUserId,
    required double quantity,
    required WasteReason reason,
    String? notes,
  }) async {
    final idempotencyKey = _uuid.v4();
    final now = DateTime.now().toUtc();
    final payload = <String, dynamic>{
      'quantity': quantity,
      'unit': item.unit,
      'wasted_at': now.toIso8601String(),
      'reason': reason.apiValue,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      'expected_version': item.version,
      'idempotency_key': idempotencyKey,
    };

    try {
      final res = await _api.post<Map<String, dynamic>>(
        '/inventory/${item.id}/waste-records',
        data: payload,
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
      );
      final result = StockMutationResult.fromJson(_unwrapDataMap(res.data));
      await _db.upsertInventoryItem(result.item);
      await _db.upsertInventoryTransaction(result.transaction);
      return (item: result.item, queuedOffline: false);
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;

      final after = (item.quantity - quantity).clamp(0.0, double.infinity);
      final updated = item.copyWith(
        quantity: after,
        status: after == 0 ? InventoryStatus.depleted : item.status,
        updatedAt: now,
      );
      await _db.upsertInventoryItem(updated);
      await _db.upsertInventoryTransaction(
        InventoryTransaction(
          id: _uuid.v4(),
          householdId: item.householdId,
          inventoryItemId: item.id,
          itemName: item.name,
          transactionType: TransactionType.wasted,
          quantityDelta: -quantity,
          quantityBefore: item.quantity,
          quantityAfter: after,
          unit: item.unit,
          reason: reason.apiValue,
          notes: notes?.trim(),
          actorUserId: actorUserId,
          idempotencyKey: idempotencyKey,
          occurredAt: now,
          createdAt: now,
        ),
      );
      await _syncService.enqueueOperation(
        householdId: item.householdId,
        operationType: SyncOperationType.recordWaste,
        entityType: 'inventory_item',
        entityId: item.id,
        baseVersion: item.version,
        payload: payload,
        idempotencyKey: idempotencyKey,
      );
      return (item: updated, queuedOffline: true);
    }
  }

  /// Records adjustment or restock (`POST /inventory/{id}/adjustments`) or queues offline.
  Future<({InventoryItem item, bool queuedOffline})> adjustStock({
    required InventoryItem item,
    required String actorUserId,
    required TransactionType transactionType,
    required double quantityDelta,
    String? reason,
    String? notes,
  }) async {
    assert(
      transactionType == TransactionType.adjusted ||
          transactionType == TransactionType.restocked,
    );
    final idempotencyKey = _uuid.v4();
    final now = DateTime.now().toUtc();
    final payload = <String, dynamic>{
      'transaction_type': transactionType.apiValue,
      'quantity_delta': quantityDelta,
      'unit': item.unit,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      'expected_version': item.version,
      'idempotency_key': idempotencyKey,
    };

    try {
      final res = await _api.post<Map<String, dynamic>>(
        '/inventory/${item.id}/adjustments',
        data: payload,
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
      );
      final result = StockMutationResult.fromJson(_unwrapDataMap(res.data));
      await _db.upsertInventoryItem(result.item);
      await _db.upsertInventoryTransaction(result.transaction);
      return (item: result.item, queuedOffline: false);
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;

      final after =
          (item.quantity + quantityDelta).clamp(0.0, double.infinity);
      final updated = item.copyWith(
        quantity: after,
        status: after == 0 ? InventoryStatus.depleted : InventoryStatus.active,
        updatedAt: now,
      );
      await _db.upsertInventoryItem(updated);
      await _db.upsertInventoryTransaction(
        InventoryTransaction(
          id: _uuid.v4(),
          householdId: item.householdId,
          inventoryItemId: item.id,
          itemName: item.name,
          transactionType: transactionType,
          quantityDelta: quantityDelta,
          quantityBefore: item.quantity,
          quantityAfter: after,
          unit: item.unit,
          reason: reason?.trim(),
          notes: notes?.trim(),
          actorUserId: actorUserId,
          idempotencyKey: idempotencyKey,
          occurredAt: now,
          createdAt: now,
        ),
      );
      await _syncService.enqueueOperation(
        householdId: item.householdId,
        operationType: transactionType == TransactionType.restocked
            ? SyncOperationType.restockInventory
            : SyncOperationType.adjustInventory,
        entityType: 'inventory_item',
        entityId: item.id,
        baseVersion: item.version,
        payload: payload,
        idempotencyKey: idempotencyKey,
      );
      return (item: updated, queuedOffline: true);
    }
  }

  Future<List<InventoryTransaction>> listItemTransactions(
    String itemId,
  ) async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '/inventory/$itemId/transactions',
        queryParameters: {'limit': 50},
      );
      final list =
          _unwrapDataList(res.data).map(InventoryTransaction.fromJson).toList();
      await _db.upsertInventoryTransactions(list);
      return list;
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        return _db.getInventoryTransactionsForItem(itemId);
      }
      rethrow;
    }
  }

  Future<({List<InventoryTransaction> items, bool fromCache})>
      listConsumptionHistory(
    String householdId, {
    String? startDate,
    String? endDate,
  }) async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '/households/$householdId/consumption-history',
        queryParameters: {
          'limit': 50,
          if (startDate != null) 'start_date': startDate,
          if (endDate != null) 'end_date': endDate,
        },
      );
      final list =
          _unwrapDataList(res.data).map(InventoryTransaction.fromJson).toList();
      await _db.upsertInventoryTransactions(list);
      return (items: list, fromCache: false);
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await _db.getHouseholdTransactions(
          householdId,
          transactionType: TransactionType.consumed,
        );
        return (items: cached, fromCache: true);
      }
      rethrow;
    }
  }

  Future<({List<InventoryTransaction> items, bool fromCache})>
      listWasteHistory(
    String householdId, {
    String? startDate,
    String? endDate,
    WasteReason? reason,
  }) async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '/households/$householdId/waste-history',
        queryParameters: {
          'limit': 50,
          if (startDate != null) 'start_date': startDate,
          if (endDate != null) 'end_date': endDate,
          if (reason != null) 'reason': reason.apiValue,
        },
      );
      final list =
          _unwrapDataList(res.data).map(InventoryTransaction.fromJson).toList();
      await _db.upsertInventoryTransactions(list);
      return (items: list, fromCache: false);
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await _db.getHouseholdTransactions(
          householdId,
          transactionType: TransactionType.wasted,
        );
        return (items: cached, fromCache: true);
      }
      rethrow;
    }
  }

  Future<({HouseholdExpiryPriorities priorities, bool fromCache})>
      getExpiryPriorities(String householdId) async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '/households/$householdId/expiry-priorities',
      );
      final payload =
          HouseholdExpiryPriorities.fromJson(_unwrapDataMap(res.data));
      await _db.upsertInventoryItems([
        ...payload.urgentAttention,
        ...payload.consumeSoon,
        ...payload.normal,
        ...payload.unknown,
        ...payload.unevaluated,
      ]);
      return (priorities: payload, fromCache: false);
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await _db.getInventoryItems(
          householdId,
          status: InventoryStatus.active,
        );
        final urgent = cached
            .where((i) => i.priority == ExpiryPriority.urgentAttention)
            .toList();
        final soon = cached
            .where((i) => i.priority == ExpiryPriority.consumeSoon)
            .toList();
        final normal =
            cached.where((i) => i.priority == ExpiryPriority.normal).toList();
        final unknown =
            cached.where((i) => i.priority == ExpiryPriority.unknown).toList();
        return (
          priorities: HouseholdExpiryPriorities(
            householdId: householdId,
            summary: PrioritySummaryCounts(
              urgentAttention: urgent.length,
              consumeSoon: soon.length,
              normal: normal.length,
              unknown: unknown.length,
              unevaluated: 0,
            ),
            urgentAttention: urgent,
            consumeSoon: soon,
            normal: normal,
            unknown: unknown,
            unevaluated: const [],
          ),
          fromCache: true,
        );
      }
      rethrow;
    }
  }

  Future<ExpiryEvaluation> triggerExpiryEvaluation(String itemId) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/inventory/$itemId/expiry-evaluations',
      data: const {'force': true},
    );
    final eval = ExpiryEvaluation.fromJson(_unwrapDataMap(res.data));
    await _db.upsertExpiryEvaluations([eval]);
    return eval;
  }

  Future<List<ExpiryEvaluation>> listExpiryEvaluations(String itemId) async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '/inventory/$itemId/expiry-evaluations',
        queryParameters: {'limit': 20},
      );
      final list =
          _unwrapDataList(res.data).map(ExpiryEvaluation.fromJson).toList();
      await _db.upsertExpiryEvaluations(list);
      return list;
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        return _db.getExpiryEvaluationsForItem(itemId);
      }
      rethrow;
    }
  }
}

/// Planner recommendations repository (MVP inventory-based recommendations only).
class PlannerRepository {
  PlannerRepository(this._api);

  final FreshlyApiClient _api;

  Future<PlannerRecommendationsPayload> getRecommendations(
    String householdId, {
    int limit = 25,
    String? categoryId,
    String? storageLocationId,
  }) async {
    final res = await _api.get<Map<String, dynamic>>(
      '/households/$householdId/planner/recommendations',
      queryParameters: {
        'limit': limit,
        if (categoryId != null) 'category_id': categoryId,
        if (storageLocationId != null)
          'storage_location_id': storageLocationId,
      },
    );
    return PlannerRecommendationsPayload.fromJson(_unwrapDataMap(res.data));
  }
}

/// AI Scanner repository enforcing user review before inventory creation.
class ScanRepository {
  ScanRepository(this._api, this._db, {Uuid? uuid})
      : _uuid = uuid ?? const Uuid();

  final FreshlyApiClient _api;
  final FreshlyDatabase _db;
  final Uuid _uuid;

  Future<ScanSession> createSession({
    required String householdId,
    required String contentType,
    required int fileSizeBytes,
    required String filename,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/households/$householdId/scan-sessions',
      data: {
        'content_type': contentType,
        'file_size_bytes': fileSizeBytes,
        'filename': filename,
      },
    );
    return ScanSession.fromJson(_unwrapDataMap(res.data));
  }

  Future<ScanSession> uploadImage({
    required String sessionId,
    required File imageFile,
    required String filename,
  }) async {
    final formData = FormData.fromMap({
      'image': await MultipartFile.fromFile(
        imageFile.path,
        filename: filename,
      ),
    });
    final res = await _api.post<Map<String, dynamic>>(
      '/scan-sessions/$sessionId/image',
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
    return ScanSession.fromJson(_unwrapDataMap(res.data));
  }

  Future<ScanSession> triggerAnalyze(String sessionId) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/scan-sessions/$sessionId/analyze',
    );
    return ScanSession.fromJson(_unwrapDataMap(res.data));
  }

  Future<ScanSessionDetail> getSession(String sessionId) async {
    final res = await _api.get<Map<String, dynamic>>(
      '/scan-sessions/$sessionId',
    );
    return ScanSessionDetail.fromJson(_unwrapDataMap(res.data));
  }

  /// Explicitly confirms user-reviewed candidate values to create an inventory item.
  Future<ConfirmScanResult> confirmScan({
    required String sessionId,
    String? candidateId,
    required String name,
    required String categoryId,
    required double quantity,
    required String unit,
    String? storageLocationId,
    StorageCondition storageCondition = StorageCondition.unknown,
    String? purchaseDate,
    String? packageDate,
    PackageDateType packageDateType = PackageDateType.unknown,
    String? notes,
  }) async {
    final idempotencyKey = _uuid.v4();
    final res = await _api.post<Map<String, dynamic>>(
      '/scan-sessions/$sessionId/confirm',
      data: {
        if (candidateId != null) 'candidate_id': candidateId,
        'name': name.trim(),
        'category_id': categoryId,
        'quantity': quantity,
        'unit': unit,
        if (storageLocationId != null) 'storage_location_id': storageLocationId,
        'storage_condition': storageCondition.apiValue,
        if (purchaseDate != null) 'purchase_date': purchaseDate,
        if (packageDate != null) 'package_date': packageDate,
        'package_date_type': packageDateType.apiValue,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        'idempotency_key': idempotencyKey,
      },
      options: Options(headers: {'Idempotency-Key': idempotencyKey}),
    );
    final result = ConfirmScanResult.fromJson(_unwrapDataMap(res.data));
    await _db.upsertInventoryItem(result.inventoryItem);
    await _db.upsertInventoryTransaction(result.initialTransaction);
    return result;
  }

  Future<ScanSession> cancelSession(String sessionId) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/scan-sessions/$sessionId/cancel',
    );
    return ScanSession.fromJson(_unwrapDataMap(res.data));
  }
}

/// Analytics repository aligned with `/analytics/*` endpoints.
class AnalyticsRepository {
  AnalyticsRepository(this._api);

  final FreshlyApiClient _api;

  Future<HouseholdAnalyticsOverview> getHouseholdOverview({
    required String householdId,
    required AnalyticsPeriod period,
    String? startDate,
    String? endDate,
  }) async {
    final res = await _api.get<Map<String, dynamic>>(
      '/households/$householdId/analytics/overview',
      queryParameters: {
        'period': period.apiValue,
        if (startDate != null) 'start_date': startDate,
        if (endDate != null) 'end_date': endDate,
      },
    );
    return HouseholdAnalyticsOverview.fromJson(_unwrapDataMap(res.data));
  }

  Future<ConsumptionAnalytics> getConsumptionAnalytics({
    required String householdId,
    required AnalyticsPeriod period,
    String? startDate,
    String? endDate,
    String groupBy = 'day',
  }) async {
    final res = await _api.get<Map<String, dynamic>>(
      '/households/$householdId/analytics/consumption',
      queryParameters: {
        'period': period.apiValue,
        'group_by': groupBy,
        if (startDate != null) 'start_date': startDate,
        if (endDate != null) 'end_date': endDate,
      },
    );
    return ConsumptionAnalytics.fromJson(_unwrapDataMap(res.data));
  }

  Future<WasteAnalytics> getWasteAnalytics({
    required String householdId,
    required AnalyticsPeriod period,
    String? startDate,
    String? endDate,
    String groupBy = 'reason',
  }) async {
    final res = await _api.get<Map<String, dynamic>>(
      '/households/$householdId/analytics/waste',
      queryParameters: {
        'period': period.apiValue,
        'group_by': groupBy,
        if (startDate != null) 'start_date': startDate,
        if (endDate != null) 'end_date': endDate,
      },
    );
    return WasteAnalytics.fromJson(_unwrapDataMap(res.data));
  }

  Future<PersonalAnalyticsOverview> getPersonalOverview({
    required AnalyticsPeriod period,
    String? householdId,
    String? startDate,
    String? endDate,
  }) async {
    final res = await _api.get<Map<String, dynamic>>(
      '/users/me/analytics/overview',
      queryParameters: {
        'period': period.apiValue,
        if (householdId != null) 'household_id': householdId,
        if (startDate != null) 'start_date': startDate,
        if (endDate != null) 'end_date': endDate,
      },
    );
    return PersonalAnalyticsOverview.fromJson(_unwrapDataMap(res.data));
  }
}

/// Notifications & preferences repository with SQLite cache.
class NotificationRepository {
  NotificationRepository(this._api, this._db);

  final FreshlyApiClient _api;
  final FreshlyDatabase _db;

  Future<({List<AppNotification> items, bool fromCache})> listNotifications({
    String? householdId,
    bool unreadOnly = false,
  }) async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '/notifications',
        queryParameters: {
          'limit': 50,
          'unread_only': unreadOnly,
          if (householdId != null) 'household_id': householdId,
        },
      );
      final list =
          _unwrapDataList(res.data).map(AppNotification.fromJson).toList();
      await _db.upsertNotifications(list);
      return (items: list, fromCache: false);
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        final cached = await _db.getNotifications(
          householdId: householdId,
          unreadOnly: unreadOnly,
        );
        return (items: cached, fromCache: true);
      }
      rethrow;
    }
  }

  Future<AppNotification> markRead(String notificationId) async {
    final res = await _api.patch<Map<String, dynamic>>(
      '/notifications/$notificationId/read',
    );
    final updated = AppNotification.fromJson(_unwrapDataMap(res.data));
    await _db.upsertNotifications([updated]);
    return updated;
  }

  Future<int> markAllRead({String? householdId}) async {
    final res = await _api.post<Map<String, dynamic>>(
      '/notifications/read-all',
      data: {
        if (householdId != null) 'household_id': householdId,
      },
    );
    return (_unwrapDataMap(res.data)['updated_count'] as num?)?.toInt() ?? 0;
  }

  Future<NotificationPreferences> getPreferences() async {
    final res = await _api.get<Map<String, dynamic>>(
      '/notification-preferences',
    );
    return NotificationPreferences.fromJson(_unwrapDataMap(res.data));
  }

  Future<NotificationPreferences> updatePreferences(
    NotificationPreferences prefs,
  ) async {
    final res = await _api.patch<Map<String, dynamic>>(
      '/notification-preferences',
      data: prefs.toUpdateJson(),
    );
    return NotificationPreferences.fromJson(_unwrapDataMap(res.data));
  }

  Future<void> registerPushDevice({
    required String fcmToken,
    String? deviceName,
  }) async {
    await _api.post<Map<String, dynamic>>(
      '/devices',
      data: {
        'token': fcmToken,
        'platform': 'ANDROID',
        if (deviceName != null) 'device_name': deviceName,
        'app_version': '1.0.0',
      },
    );
  }
}

Map<String, dynamic> _unwrapDataMap(Map<String, dynamic>? body) {
  final data = body?['data'];
  if (data is Map<String, dynamic>) {
    return data;
  }
  throw const ApiException(
    code: 'INVALID_RESPONSE_ENVELOPE',
    message: 'Unexpected response format from Freshly server.',
  );
}

List<Map<String, dynamic>> _unwrapDataList(Map<String, dynamic>? body) {
  final data = body?['data'];
  if (data is List) {
    return data.whereType<Map<String, dynamic>>().toList();
  }
  return const [];
}
