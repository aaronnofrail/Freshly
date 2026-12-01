import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/enums.dart';
import '../models/feature_models.dart';
import '../models/household_models.dart';
import '../models/inventory_models.dart';

typedef DatabaseOpener = Future<Database> Function();

/// Local SQLite persistence for offline reads, queued mutations, and sync cursors.
class FreshlyDatabase {
  FreshlyDatabase({
    DatabaseOpener? openOverride,
    this.dbName = 'freshly_mobile.db',
  }) : _openOverride = openOverride;

  final DatabaseOpener? _openOverride;
  final String dbName;

  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null && existing.isOpen) {
      return existing;
    }
    if (_openOverride != null) {
      _db = await _openOverride!();
      return _db!;
    }
    final dir = await getDatabasesPath();
    final path = p.join(dir, dbName);
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: onCreate,
    );
    return _db!;
  }

  /// Exposed for tests using `sqflite_common_ffi` in-memory databases.
  static Future<void> onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE households (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        timezone TEXT NOT NULL,
        created_by TEXT NOT NULL,
        status TEXT NOT NULL,
        my_role TEXT,
        member_count INTEGER,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE storage_locations (
        id TEXT PRIMARY KEY,
        household_id TEXT NOT NULL,
        name TEXT NOT NULL,
        storage_type TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        archived_at TEXT
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_storage_locations_household ON storage_locations (household_id)',
    );

    await db.execute('''
      CREATE TABLE food_categories (
        id TEXT PRIMARY KEY,
        parent_id TEXT,
        slug TEXT NOT NULL,
        name TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE measurement_units (
        code TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        dimension TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE inventory_items (
        id TEXT PRIMARY KEY,
        household_id TEXT NOT NULL,
        food_product_id TEXT,
        name TEXT NOT NULL,
        category_id TEXT NOT NULL,
        category_name TEXT,
        quantity REAL NOT NULL,
        unit TEXT NOT NULL,
        storage_location_id TEXT,
        storage_location_name TEXT,
        storage_condition TEXT NOT NULL,
        purchase_date TEXT,
        package_date TEXT,
        package_date_type TEXT NOT NULL,
        opened_at TEXT,
        estimated_shelf_life_end TEXT,
        notes TEXT,
        status TEXT NOT NULL,
        priority TEXT NOT NULL,
        latest_evaluation_json TEXT,
        version INTEGER NOT NULL DEFAULT 1,
        created_by TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_local_only INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_inventory_items_household ON inventory_items (household_id, status, priority)',
    );

    await db.execute('''
      CREATE TABLE inventory_transactions (
        id TEXT PRIMARY KEY,
        household_id TEXT NOT NULL,
        inventory_item_id TEXT NOT NULL,
        item_name TEXT,
        transaction_type TEXT NOT NULL,
        quantity_delta REAL NOT NULL,
        quantity_before REAL NOT NULL,
        quantity_after REAL NOT NULL,
        unit TEXT NOT NULL,
        reason TEXT,
        notes TEXT,
        actor_user_id TEXT NOT NULL,
        idempotency_key TEXT,
        occurred_at TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_inventory_tx_item ON inventory_transactions (inventory_item_id, created_at)',
    );
    await db.execute(
      'CREATE INDEX idx_inventory_tx_household ON inventory_transactions (household_id, transaction_type, created_at)',
    );

    await db.execute('''
      CREATE TABLE expiry_evaluations (
        id TEXT PRIMARY KEY,
        household_id TEXT NOT NULL,
        inventory_item_id TEXT NOT NULL,
        evaluation_status TEXT NOT NULL,
        priority TEXT NOT NULL,
        date_basis TEXT NOT NULL,
        evaluated_date TEXT,
        explanation TEXT NOT NULL,
        missing_information_json TEXT NOT NULL,
        shelf_life_rule_id TEXT,
        rule_reference TEXT,
        rule_version TEXT,
        input_snapshot_json TEXT,
        disclaimer TEXT NOT NULL,
        evaluated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_expiry_eval_item ON expiry_evaluations (inventory_item_id, evaluated_at)',
    );

    await db.execute('''
      CREATE TABLE notifications (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        household_id TEXT,
        notification_type TEXT NOT NULL,
        title TEXT NOT NULL,
        message TEXT NOT NULL,
        reference_type TEXT,
        reference_id TEXT,
        read_at TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE pending_sync_operations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        idempotency_key TEXT NOT NULL UNIQUE,
        household_id TEXT NOT NULL,
        device_id TEXT NOT NULL,
        operation_type TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        entity_id TEXT,
        base_version INTEGER,
        client_timestamp TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        status TEXT NOT NULL,
        error_code TEXT,
        error_message TEXT,
        server_result_json TEXT,
        retry_count INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_pending_sync_status ON pending_sync_operations (status, created_at)',
    );

    await db.execute('''
      CREATE TABLE sync_cursors (
        household_id TEXT PRIMARY KEY,
        cursor TEXT NOT NULL,
        last_synced_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> close() async {
    final db = _db;
    if (db != null && db.isOpen) {
      await db.close();
      _db = null;
    }
  }

  // =========================================================================
  // Households & Catalog
  // =========================================================================

  Future<void> replaceHouseholds(List<Household> households) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('households');
      for (final h in households) {
        await txn.insert(
          'households',
          _householdToRow(h),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> upsertHouseholds(List<Household> households) async {
    if (households.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final h in households) {
        await txn.insert(
          'households',
          _householdToRow(h),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<Household>> getHouseholds() async {
    final db = await database;
    final rows = await db.query('households', orderBy: 'name ASC');
    return rows.map(_householdFromRow).toList();
  }

  Future<void> upsertStorageLocations(List<StorageLocation> locations) async {
    if (locations.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final loc in locations) {
        await txn.insert(
          'storage_locations',
          {
            'id': loc.id,
            'household_id': loc.householdId,
            'name': loc.name,
            'storage_type': loc.storageType.apiValue,
            'created_at': loc.createdAt.toUtc().toIso8601String(),
            'updated_at': loc.updatedAt.toUtc().toIso8601String(),
            'archived_at': loc.archivedAt?.toUtc().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<StorageLocation>> getStorageLocations(
    String householdId, {
    bool includeArchived = false,
  }) async {
    final db = await database;
    final rows = await db.query(
      'storage_locations',
      where: includeArchived
          ? 'household_id = ?'
          : 'household_id = ? AND archived_at IS NULL',
      whereArgs: [householdId],
      orderBy: 'name ASC',
    );
    return rows
        .map(
          (r) => StorageLocation(
            id: r['id'] as String,
            householdId: r['household_id'] as String,
            name: r['name'] as String,
            storageType:
                StorageLocationType.fromApi(r['storage_type'] as String?),
            createdAt: DateTime.tryParse(r['created_at'] as String? ?? '') ??
                DateTime.now().toUtc(),
            updatedAt: DateTime.tryParse(r['updated_at'] as String? ?? '') ??
                DateTime.now().toUtc(),
            archivedAt: r['archived_at'] != null
                ? DateTime.tryParse(r['archived_at'] as String)
                : null,
          ),
        )
        .toList();
  }

  Future<void> upsertFoodCategories(List<FoodCategory> categories) async {
    if (categories.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final c in categories) {
        await txn.insert(
          'food_categories',
          {
            'id': c.id,
            'parent_id': c.parentId,
            'slug': c.slug,
            'name': c.name,
            'sort_order': c.sortOrder,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<FoodCategory>> getFoodCategories() async {
    final db = await database;
    final rows =
        await db.query('food_categories', orderBy: 'sort_order ASC, name ASC');
    return rows
        .map(
          (r) => FoodCategory(
            id: r['id'] as String,
            parentId: r['parent_id'] as String?,
            slug: r['slug'] as String? ?? '',
            name: r['name'] as String,
            sortOrder: (r['sort_order'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList();
  }

  Future<void> upsertMeasurementUnits(List<MeasurementUnit> units) async {
    if (units.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final u in units) {
        await txn.insert(
          'measurement_units',
          {
            'code': u.code,
            'name': u.name,
            'dimension': u.dimension.apiValue,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<MeasurementUnit>> getMeasurementUnits() async {
    final db = await database;
    final rows = await db.query('measurement_units', orderBy: 'name ASC');
    return rows
        .map(
          (r) => MeasurementUnit(
            code: r['code'] as String,
            name: r['name'] as String,
            dimension: UnitDimension.fromApi(r['dimension'] as String?),
          ),
        )
        .toList();
  }

  // =========================================================================
  // Inventory Items & Transactions & Evaluations
  // =========================================================================

  Future<void> upsertInventoryItem(InventoryItem item) async {
    final db = await database;
    await db.insert(
      'inventory_items',
      _inventoryItemToRow(item),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertInventoryItems(List<InventoryItem> items) async {
    if (items.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final item in items) {
        await txn.insert(
          'inventory_items',
          _inventoryItemToRow(item),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> replaceHouseholdInventory(
    String householdId,
    List<InventoryItem> serverItems,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      // Preserve local-only items created offline until they are synced.
      await txn.delete(
        'inventory_items',
        where: 'household_id = ? AND is_local_only = 0',
        whereArgs: [householdId],
      );
      for (final item in serverItems) {
        await txn.insert(
          'inventory_items',
          _inventoryItemToRow(item),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> deleteInventoryItemById(String id) async {
    final db = await database;
    await db.delete('inventory_items', where: 'id = ?', whereArgs: [id]);
  }

  Future<InventoryItem?> getInventoryItemById(String id) async {
    final db = await database;
    final rows = await db.query(
      'inventory_items',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _inventoryItemFromRow(rows.first);
  }

  Future<List<InventoryItem>> getInventoryItems(
    String householdId, {
    String? search,
    String? categoryId,
    String? storageLocationId,
    ExpiryPriority? priority,
    InventoryStatus? status,
  }) async {
    final db = await database;
    final clauses = <String>['household_id = ?'];
    final args = <Object?>[householdId];

    if (status != null) {
      clauses.add('status = ?');
      args.add(status.apiValue);
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      clauses.add('category_id = ?');
      args.add(categoryId);
    }
    if (storageLocationId != null && storageLocationId.isNotEmpty) {
      clauses.add('storage_location_id = ?');
      args.add(storageLocationId);
    }
    if (priority != null) {
      clauses.add('priority = ?');
      args.add(priority.apiValue);
    }
    if (search != null && search.trim().isNotEmpty) {
      clauses.add('LOWER(name) LIKE ?');
      args.add('%${search.trim().toLowerCase()}%');
    }

    final rows = await db.query(
      'inventory_items',
      where: clauses.join(' AND '),
      whereArgs: args,
      orderBy: 'updated_at DESC',
    );
    return rows.map(_inventoryItemFromRow).toList();
  }

  Future<void> upsertInventoryTransaction(InventoryTransaction tx) async {
    final db = await database;
    await db.insert(
      'inventory_transactions',
      _transactionToRow(tx),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertInventoryTransactions(
    List<InventoryTransaction> txs,
  ) async {
    if (txs.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final tx in txs) {
        await txn.insert(
          'inventory_transactions',
          _transactionToRow(tx),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<InventoryTransaction>> getInventoryTransactionsForItem(
    String inventoryItemId,
  ) async {
    final db = await database;
    final rows = await db.query(
      'inventory_transactions',
      where: 'inventory_item_id = ?',
      whereArgs: [inventoryItemId],
      orderBy: 'created_at DESC',
    );
    return rows.map(_transactionFromRow).toList();
  }

  Future<List<InventoryTransaction>> getHouseholdTransactions(
    String householdId, {
    TransactionType? transactionType,
  }) async {
    final db = await database;
    final rows = await db.query(
      'inventory_transactions',
      where: transactionType != null
          ? 'household_id = ? AND transaction_type = ?'
          : 'household_id = ?',
      whereArgs: transactionType != null
          ? [householdId, transactionType.apiValue]
          : [householdId],
      orderBy: 'created_at DESC',
    );
    return rows.map(_transactionFromRow).toList();
  }

  Future<void> upsertExpiryEvaluations(List<ExpiryEvaluation> evals) async {
    if (evals.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final eval in evals) {
        await txn.insert(
          'expiry_evaluations',
          _evaluationToRow(eval),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<ExpiryEvaluation>> getExpiryEvaluationsForItem(
    String inventoryItemId,
  ) async {
    final db = await database;
    final rows = await db.query(
      'expiry_evaluations',
      where: 'inventory_item_id = ?',
      whereArgs: [inventoryItemId],
      orderBy: 'evaluated_at DESC',
    );
    return rows.map(_evaluationFromRow).toList();
  }

  // =========================================================================
  // Notifications
  // =========================================================================

  Future<void> upsertNotifications(List<AppNotification> items) async {
    if (items.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final n in items) {
        await txn.insert(
          'notifications',
          {
            'id': n.id,
            'user_id': n.userId,
            'household_id': n.householdId,
            'notification_type': n.notificationType.apiValue,
            'title': n.title,
            'message': n.message,
            'reference_type': n.referenceType,
            'reference_id': n.referenceId,
            'read_at': n.readAt?.toUtc().toIso8601String(),
            'created_at': n.createdAt.toUtc().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<AppNotification>> getNotifications({
    String? householdId,
    bool unreadOnly = false,
  }) async {
    final db = await database;
    final clauses = <String>[];
    final args = <Object?>[];

    if (householdId != null && householdId.isNotEmpty) {
      clauses.add('(household_id = ? OR household_id IS NULL)');
      args.add(householdId);
    }
    if (unreadOnly) {
      clauses.add('read_at IS NULL');
    }

    final rows = await db.query(
      'notifications',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
    );

    return rows
        .map(
          (r) => AppNotification(
            id: r['id'] as String,
            userId: r['user_id'] as String,
            householdId: r['household_id'] as String?,
            notificationType:
                NotificationType.fromApi(r['notification_type'] as String?),
            title: r['title'] as String,
            message: r['message'] as String,
            referenceType: r['reference_type'] as String?,
            referenceId: r['reference_id'] as String?,
            readAt: r['read_at'] != null
                ? DateTime.tryParse(r['read_at'] as String)
                : null,
            createdAt: DateTime.tryParse(r['created_at'] as String? ?? '') ??
                DateTime.now().toUtc(),
          ),
        )
        .toList();
  }

  // =========================================================================
  // Durable Pending Sync Queue & Cursors
  // =========================================================================

  /// Enqueues an offline operation idempotently by `idempotencyKey`.
  Future<void> enqueueOperation(PendingOperation operation) async {
    final db = await database;
    await db.insert(
      'pending_sync_operations',
      {
        'idempotency_key': operation.idempotencyKey,
        'household_id': operation.householdId,
        'device_id': operation.deviceId,
        'operation_type': operation.operationType.apiValue,
        'entity_type': operation.entityType,
        'entity_id': operation.entityId,
        'base_version': operation.baseVersion,
        'client_timestamp': operation.clientTimestamp.toUtc().toIso8601String(),
        'payload_json': jsonEncode(operation.payload),
        'status': operation.status.apiValue,
        'error_code': operation.errorCode,
        'error_message': operation.errorMessage,
        'server_result_json': operation.serverResult != null
            ? jsonEncode(operation.serverResult)
            : null,
        'retry_count': operation.retryCount,
        'created_at': operation.createdAt.toUtc().toIso8601String(),
        'updated_at': operation.updatedAt.toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<PendingOperation>> getQueuedOperations({
    String? householdId,
    List<SyncOperationStatus>? statuses,
  }) async {
    final db = await database;
    final clauses = <String>[];
    final args = <Object?>[];

    if (householdId != null && householdId.isNotEmpty) {
      clauses.add('household_id = ?');
      args.add(householdId);
    }
    if (statuses != null && statuses.isNotEmpty) {
      final placeholders = List.filled(statuses.length, '?').join(', ');
      clauses.add('status IN ($placeholders)');
      args.addAll(statuses.map((s) => s.apiValue));
    }

    final rows = await db.query(
      'pending_sync_operations',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at ASC, id ASC',
    );
    return rows.map(_pendingOpFromRow).toList();
  }

  Future<void> markOperationsSyncing(List<String> idempotencyKeys) async {
    if (idempotencyKeys.isEmpty) return;
    final db = await database;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      for (final key in idempotencyKeys) {
        await txn.update(
          'pending_sync_operations',
          {'status': SyncOperationStatus.syncing.apiValue, 'updated_at': now},
          where: 'idempotency_key = ?',
          whereArgs: [key],
        );
      }
    });
  }

  Future<void> updateOperationStatus({
    required String idempotencyKey,
    required SyncOperationStatus status,
    String? errorCode,
    String? errorMessage,
    Map<String, dynamic>? serverResult,
    bool incrementRetry = false,
  }) async {
    final db = await database;
    final now = DateTime.now().toUtc().toIso8601String();
    final existing = await db.query(
      'pending_sync_operations',
      columns: ['retry_count'],
      where: 'idempotency_key = ?',
      whereArgs: [idempotencyKey],
      limit: 1,
    );
    final currentRetries = existing.isNotEmpty
        ? (existing.first['retry_count'] as num?)?.toInt() ?? 0
        : 0;

    await db.update(
      'pending_sync_operations',
      {
        'status': status.apiValue,
        'error_code': errorCode,
        'error_message': errorMessage,
        'server_result_json':
            serverResult != null ? jsonEncode(serverResult) : null,
        'retry_count': incrementRetry ? currentRetries + 1 : currentRetries,
        'updated_at': now,
      },
      where: 'idempotency_key = ?',
      whereArgs: [idempotencyKey],
    );
  }

  /// Explicitly removes a synced or user-dismissed operation from the queue.
  Future<void> deleteOperation(String idempotencyKey) async {
    final db = await database;
    await db.delete(
      'pending_sync_operations',
      where: 'idempotency_key = ?',
      whereArgs: [idempotencyKey],
    );
  }

  /// Re-queues a failed or conflicted operation as `PENDING` for retry.
  Future<void> retryOperation(String idempotencyKey) async {
    await updateOperationStatus(
      idempotencyKey: idempotencyKey,
      status: SyncOperationStatus.pending,
      errorCode: null,
      errorMessage: null,
      serverResult: null,
    );
  }

  Future<String?> getSyncCursor(String scopeKey) async {
    final db = await database;
    final rows = await db.query(
      'sync_cursors',
      where: 'household_id = ?',
      whereArgs: [scopeKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['cursor'] as String?;
  }

  Future<DateTime?> getLastSyncedAt(String scopeKey) async {
    final db = await database;
    final rows = await db.query(
      'sync_cursors',
      where: 'household_id = ?',
      whereArgs: [scopeKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final raw = rows.first['last_synced_at'] as String?;
    return raw != null ? DateTime.tryParse(raw) : null;
  }

  Future<void> saveSyncCursor({
    required String scopeKey,
    required String cursor,
    required DateTime lastSyncedAt,
  }) async {
    final db = await database;
    await db.insert(
      'sync_cursors',
      {
        'household_id': scopeKey,
        'cursor': cursor,
        'last_synced_at': lastSyncedAt.toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clearAllUserData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('households');
      await txn.delete('storage_locations');
      await txn.delete('inventory_items');
      await txn.delete('inventory_transactions');
      await txn.delete('expiry_evaluations');
      await txn.delete('notifications');
      await txn.delete('pending_sync_operations');
      await txn.delete('sync_cursors');
    });
  }

  // =========================================================================
  // Row Mapping Helpers
  // =========================================================================

  Map<String, Object?> _householdToRow(Household h) => {
        'id': h.id,
        'name': h.name,
        'timezone': h.timezone,
        'created_by': h.createdBy,
        'status': h.status.apiValue,
        'my_role': h.myRole?.apiValue,
        'member_count': h.memberCount,
        'created_at': h.createdAt.toUtc().toIso8601String(),
        'updated_at': h.updatedAt.toUtc().toIso8601String(),
        'deleted_at': h.deletedAt?.toUtc().toIso8601String(),
      };

  Household _householdFromRow(Map<String, Object?> r) => Household(
        id: r['id'] as String,
        name: r['name'] as String,
        timezone: r['timezone'] as String? ?? 'UTC',
        createdBy: r['created_by'] as String? ?? '',
        status: HouseholdStatus.fromApi(r['status'] as String?),
        myRole: r['my_role'] != null
            ? HouseholdRole.fromApi(r['my_role'] as String?)
            : null,
        memberCount: (r['member_count'] as num?)?.toInt(),
        createdAt: DateTime.tryParse(r['created_at'] as String? ?? '') ??
            DateTime.now().toUtc(),
        updatedAt: DateTime.tryParse(r['updated_at'] as String? ?? '') ??
            DateTime.now().toUtc(),
        deletedAt: r['deleted_at'] != null
            ? DateTime.tryParse(r['deleted_at'] as String)
            : null,
      );

  Map<String, Object?> _inventoryItemToRow(InventoryItem item) => {
        'id': item.id,
        'household_id': item.householdId,
        'food_product_id': item.foodProductId,
        'name': item.name,
        'category_id': item.categoryId,
        'category_name': item.categoryName,
        'quantity': item.quantity,
        'unit': item.unit,
        'storage_location_id': item.storageLocationId,
        'storage_location_name': item.storageLocationName,
        'storage_condition': item.storageCondition.apiValue,
        'purchase_date': item.purchaseDate,
        'package_date': item.packageDate,
        'package_date_type': item.packageDateType.apiValue,
        'opened_at': item.openedAt?.toUtc().toIso8601String(),
        'estimated_shelf_life_end': item.estimatedShelfLifeEnd,
        'notes': item.notes,
        'status': item.status.apiValue,
        'priority': item.priority.apiValue,
        'latest_evaluation_json': item.latestEvaluation != null
            ? jsonEncode(item.latestEvaluation!.toJson())
            : null,
        'version': item.version,
        'created_by': item.createdBy,
        'created_at': item.createdAt.toUtc().toIso8601String(),
        'updated_at': item.updatedAt.toUtc().toIso8601String(),
        'is_local_only': item.isLocalOnly ? 1 : 0,
      };

  InventoryItem _inventoryItemFromRow(Map<String, Object?> r) {
    final evalRaw = r['latest_evaluation_json'] as String?;
    ExpiryEvaluation? eval;
    if (evalRaw != null && evalRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(evalRaw);
        if (decoded is Map<String, dynamic>) {
          eval = ExpiryEvaluation.fromJson(decoded);
        }
      } catch (_) {
        eval = null;
      }
    }

    return InventoryItem(
      id: r['id'] as String,
      householdId: r['household_id'] as String,
      foodProductId: r['food_product_id'] as String?,
      name: r['name'] as String,
      categoryId: r['category_id'] as String? ?? '',
      categoryName: r['category_name'] as String?,
      quantity: (r['quantity'] as num?)?.toDouble() ?? 0.0,
      unit: r['unit'] as String? ?? 'piece',
      storageLocationId: r['storage_location_id'] as String?,
      storageLocationName: r['storage_location_name'] as String?,
      storageCondition:
          StorageCondition.fromApi(r['storage_condition'] as String?),
      purchaseDate: r['purchase_date'] as String?,
      packageDate: r['package_date'] as String?,
      packageDateType:
          PackageDateType.fromApi(r['package_date_type'] as String?),
      openedAt: r['opened_at'] != null
          ? DateTime.tryParse(r['opened_at'] as String)
          : null,
      estimatedShelfLifeEnd: r['estimated_shelf_life_end'] as String?,
      notes: r['notes'] as String?,
      status: InventoryStatus.fromApi(r['status'] as String?),
      priority: ExpiryPriority.fromApi(r['priority'] as String?),
      latestEvaluation: eval,
      version: (r['version'] as num?)?.toInt() ?? 1,
      createdBy: r['created_by'] as String? ?? '',
      createdAt: DateTime.tryParse(r['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAt: DateTime.tryParse(r['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      isLocalOnly: (r['is_local_only'] as num?)?.toInt() == 1,
    );
  }

  Map<String, Object?> _transactionToRow(InventoryTransaction tx) => {
        'id': tx.id,
        'household_id': tx.householdId,
        'inventory_item_id': tx.inventoryItemId,
        'item_name': tx.itemName,
        'transaction_type': tx.transactionType.apiValue,
        'quantity_delta': tx.quantityDelta,
        'quantity_before': tx.quantityBefore,
        'quantity_after': tx.quantityAfter,
        'unit': tx.unit,
        'reason': tx.reason,
        'notes': tx.notes,
        'actor_user_id': tx.actorUserId,
        'idempotency_key': tx.idempotencyKey,
        'occurred_at': tx.occurredAt.toUtc().toIso8601String(),
        'created_at': tx.createdAt.toUtc().toIso8601String(),
      };

  InventoryTransaction _transactionFromRow(Map<String, Object?> r) =>
      InventoryTransaction(
        id: r['id'] as String,
        householdId: r['household_id'] as String,
        inventoryItemId: r['inventory_item_id'] as String,
        itemName: r['item_name'] as String?,
        transactionType:
            TransactionType.fromApi(r['transaction_type'] as String?),
        quantityDelta: (r['quantity_delta'] as num?)?.toDouble() ?? 0.0,
        quantityBefore: (r['quantity_before'] as num?)?.toDouble() ?? 0.0,
        quantityAfter: (r['quantity_after'] as num?)?.toDouble() ?? 0.0,
        unit: r['unit'] as String? ?? '',
        reason: r['reason'] as String?,
        notes: r['notes'] as String?,
        actorUserId: r['actor_user_id'] as String? ?? '',
        idempotencyKey: r['idempotency_key'] as String?,
        occurredAt: DateTime.tryParse(r['occurred_at'] as String? ?? '') ??
            DateTime.now().toUtc(),
        createdAt: DateTime.tryParse(r['created_at'] as String? ?? '') ??
            DateTime.now().toUtc(),
      );

  Map<String, Object?> _evaluationToRow(ExpiryEvaluation eval) => {
        'id': eval.id,
        'household_id': eval.householdId,
        'inventory_item_id': eval.inventoryItemId,
        'evaluation_status': eval.evaluationStatus.apiValue,
        'priority': eval.priority.apiValue,
        'date_basis': eval.dateBasis.apiValue,
        'evaluated_date': eval.evaluatedDate,
        'explanation': eval.explanation,
        'missing_information_json': jsonEncode(eval.missingInformation),
        'shelf_life_rule_id': eval.shelfLifeRuleId,
        'rule_reference': eval.ruleReference,
        'rule_version': eval.ruleVersion,
        'input_snapshot_json': eval.inputSnapshot != null
            ? jsonEncode(eval.inputSnapshot)
            : null,
        'disclaimer': eval.disclaimer,
        'evaluated_at': eval.evaluatedAt.toUtc().toIso8601String(),
      };

  ExpiryEvaluation _evaluationFromRow(Map<String, Object?> r) {
    final missingRaw = jsonDecode(
      r['missing_information_json'] as String? ?? '[]',
    );
    final snapshotRaw = r['input_snapshot_json'] as String?;
    Map<String, dynamic>? snapshot;
    if (snapshotRaw != null && snapshotRaw.isNotEmpty) {
      final decoded = jsonDecode(snapshotRaw);
      if (decoded is Map<String, dynamic>) {
        snapshot = decoded;
      }
    }
    return ExpiryEvaluation(
      id: r['id'] as String,
      householdId: r['household_id'] as String,
      inventoryItemId: r['inventory_item_id'] as String,
      evaluationStatus:
          EvaluationStatus.fromApi(r['evaluation_status'] as String?),
      priority: ExpiryPriority.fromApi(r['priority'] as String?),
      dateBasis: DateBasis.fromApi(r['date_basis'] as String?),
      evaluatedDate: r['evaluated_date'] as String?,
      explanation: r['explanation'] as String? ?? '',
      missingInformation: missingRaw is List
          ? missingRaw.map((e) => e.toString()).toList()
          : const [],
      shelfLifeRuleId: r['shelf_life_rule_id'] as String?,
      ruleReference: r['rule_reference'] as String?,
      ruleVersion: r['rule_version'] as String?,
      inputSnapshot: snapshot,
      disclaimer: r['disclaimer'] as String? ??
          'Expiry priorities are consumption decision support signals, not a food safety certification.',
      evaluatedAt: DateTime.tryParse(r['evaluated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  PendingOperation _pendingOpFromRow(Map<String, Object?> r) {
    final payloadRaw = jsonDecode(r['payload_json'] as String? ?? '{}');
    final serverResultStr = r['server_result_json'] as String?;
    Map<String, dynamic>? serverResult;
    if (serverResultStr != null && serverResultStr.isNotEmpty) {
      final decoded = jsonDecode(serverResultStr);
      if (decoded is Map<String, dynamic>) {
        serverResult = decoded;
      }
    }

    return PendingOperation(
      id: (r['id'] as num?)?.toInt(),
      idempotencyKey: r['idempotency_key'] as String,
      householdId: r['household_id'] as String,
      deviceId: r['device_id'] as String,
      operationType: SyncOperationType.fromApi(r['operation_type'] as String?),
      entityType: r['entity_type'] as String,
      entityId: r['entity_id'] as String?,
      baseVersion: (r['base_version'] as num?)?.toInt(),
      clientTimestamp:
          DateTime.tryParse(r['client_timestamp'] as String? ?? '') ??
              DateTime.now().toUtc(),
      payload: payloadRaw is Map<String, dynamic> ? payloadRaw : const {},
      status: SyncOperationStatus.fromApi(r['status'] as String?),
      errorCode: r['error_code'] as String?,
      errorMessage: r['error_message'] as String?,
      serverResult: serverResult,
      retryCount: (r['retry_count'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(r['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAt: DateTime.tryParse(r['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
