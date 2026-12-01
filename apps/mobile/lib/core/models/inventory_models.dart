import 'enums.dart';

class ExpiryEvaluation {
  const ExpiryEvaluation({
    required this.id,
    required this.householdId,
    required this.inventoryItemId,
    required this.evaluationStatus,
    required this.priority,
    required this.dateBasis,
    this.evaluatedDate,
    required this.explanation,
    required this.missingInformation,
    this.shelfLifeRuleId,
    this.ruleReference,
    this.ruleVersion,
    this.inputSnapshot,
    this.disclaimer =
        'Expiry priorities are consumption decision support signals, not a food safety certification.',
    required this.evaluatedAt,
  });

  final String id;
  final String householdId;
  final String inventoryItemId;
  final EvaluationStatus evaluationStatus;
  final ExpiryPriority priority;
  final DateBasis dateBasis;
  final String? evaluatedDate;
  final String explanation;
  final List<String> missingInformation;
  final String? shelfLifeRuleId;
  final String? ruleReference;
  final String? ruleVersion;
  final Map<String, dynamic>? inputSnapshot;
  final String disclaimer;
  final DateTime evaluatedAt;

  factory ExpiryEvaluation.fromJson(Map<String, dynamic> json) {
    final missingRaw = json['missing_information'];
    return ExpiryEvaluation(
      id: json['id'] as String,
      householdId: json['household_id'] as String? ?? '',
      inventoryItemId: json['inventory_item_id'] as String,
      evaluationStatus:
          EvaluationStatus.fromApi(json['evaluation_status'] as String?),
      priority: ExpiryPriority.fromApi(json['priority'] as String?),
      dateBasis: DateBasis.fromApi(json['date_basis'] as String?),
      evaluatedDate: json['evaluated_date'] as String?,
      explanation: json['explanation'] as String? ??
          'Insufficient information to evaluate priority.',
      missingInformation: missingRaw is List
          ? missingRaw.map((e) => e.toString()).toList()
          : const [],
      shelfLifeRuleId: json['shelf_life_rule_id'] as String?,
      ruleReference: json['rule_reference'] as String?,
      ruleVersion: json['rule_version'] as String?,
      inputSnapshot: json['input_snapshot'] is Map<String, dynamic>
          ? json['input_snapshot'] as Map<String, dynamic>
          : null,
      disclaimer: json['disclaimer'] as String? ??
          'Expiry priorities are consumption decision support signals, not a food safety certification.',
      evaluatedAt: DateTime.tryParse(json['evaluated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'household_id': householdId,
      'inventory_item_id': inventoryItemId,
      'evaluation_status': evaluationStatus.apiValue,
      'priority': priority.apiValue,
      'date_basis': dateBasis.apiValue,
      'evaluated_date': evaluatedDate,
      'explanation': explanation,
      'missing_information': missingInformation,
      'shelf_life_rule_id': shelfLifeRuleId,
      'rule_reference': ruleReference,
      'rule_version': ruleVersion,
      'input_snapshot': inputSnapshot,
      'disclaimer': disclaimer,
      'evaluated_at': evaluatedAt.toUtc().toIso8601String(),
    };
  }
}

class InventoryItem {
  const InventoryItem({
    required this.id,
    required this.householdId,
    this.foodProductId,
    required this.name,
    required this.categoryId,
    this.categoryName,
    required this.quantity,
    required this.unit,
    this.storageLocationId,
    this.storageLocationName,
    this.storageCondition = StorageCondition.unknown,
    this.purchaseDate,
    this.packageDate,
    this.packageDateType = PackageDateType.unknown,
    this.openedAt,
    this.estimatedShelfLifeEnd,
    this.notes,
    required this.status,
    required this.priority,
    this.latestEvaluation,
    required this.version,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.isLocalOnly = false,
  });

  final String id;
  final String householdId;
  final String? foodProductId;
  final String name;
  final String categoryId;
  final String? categoryName;
  final double quantity;
  final String unit;
  final String? storageLocationId;
  final String? storageLocationName;
  final StorageCondition storageCondition;
  final String? purchaseDate; // YYYY-MM-DD
  final String? packageDate; // YYYY-MM-DD
  final PackageDateType packageDateType;
  final DateTime? openedAt;
  final String? estimatedShelfLifeEnd; // YYYY-MM-DD
  final String? notes;
  final InventoryStatus status;
  final ExpiryPriority priority;
  final ExpiryEvaluation? latestEvaluation;
  final int version;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isLocalOnly;

  factory InventoryItem.fromJson(Map<String, dynamic> json) {
    return InventoryItem(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      foodProductId: json['food_product_id'] as String?,
      name: json['name'] as String,
      categoryId: json['category_id'] as String? ?? '',
      categoryName: json['category_name'] as String?,
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0.0,
      unit: json['unit'] as String? ?? 'piece',
      storageLocationId: json['storage_location_id'] as String?,
      storageLocationName: json['storage_location_name'] as String?,
      storageCondition:
          StorageCondition.fromApi(json['storage_condition'] as String?),
      purchaseDate: json['purchase_date'] as String?,
      packageDate: json['package_date'] as String?,
      packageDateType:
          PackageDateType.fromApi(json['package_date_type'] as String?),
      openedAt: json['opened_at'] != null
          ? DateTime.tryParse(json['opened_at'] as String)
          : null,
      estimatedShelfLifeEnd: json['estimated_shelf_life_end'] as String?,
      notes: json['notes'] as String?,
      status: InventoryStatus.fromApi(json['status'] as String?),
      priority: ExpiryPriority.fromApi(json['priority'] as String?),
      latestEvaluation: json['latest_evaluation'] is Map<String, dynamic>
          ? ExpiryEvaluation.fromJson(
              json['latest_evaluation'] as Map<String, dynamic>)
          : null,
      version: (json['version'] as num?)?.toInt() ?? 1,
      createdBy: json['created_by'] as String? ?? '',
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      isLocalOnly: json['is_local_only'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'household_id': householdId,
      'food_product_id': foodProductId,
      'name': name,
      'category_id': categoryId,
      'category_name': categoryName,
      'quantity': quantity,
      'unit': unit,
      'storage_location_id': storageLocationId,
      'storage_location_name': storageLocationName,
      'storage_condition': storageCondition.apiValue,
      'purchase_date': purchaseDate,
      'package_date': packageDate,
      'package_date_type': packageDateType.apiValue,
      'opened_at': openedAt?.toUtc().toIso8601String(),
      'estimated_shelf_life_end': estimatedShelfLifeEnd,
      'notes': notes,
      'status': status.apiValue,
      'priority': priority.apiValue,
      'latest_evaluation': latestEvaluation?.toJson(),
      'version': version,
      'created_by': createdBy,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'is_local_only': isLocalOnly,
    };
  }

  InventoryItem copyWith({
    String? foodProductId,
    String? name,
    String? categoryId,
    String? categoryName,
    double? quantity,
    String? unit,
    String? storageLocationId,
    String? storageLocationName,
    StorageCondition? storageCondition,
    String? purchaseDate,
    String? packageDate,
    PackageDateType? packageDateType,
    DateTime? openedAt,
    String? estimatedShelfLifeEnd,
    String? notes,
    InventoryStatus? status,
    ExpiryPriority? priority,
    ExpiryEvaluation? latestEvaluation,
    int? version,
    DateTime? updatedAt,
    bool? isLocalOnly,
  }) {
    return InventoryItem(
      id: id,
      householdId: householdId,
      foodProductId: foodProductId ?? this.foodProductId,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      storageLocationId: storageLocationId ?? this.storageLocationId,
      storageLocationName: storageLocationName ?? this.storageLocationName,
      storageCondition: storageCondition ?? this.storageCondition,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      packageDate: packageDate ?? this.packageDate,
      packageDateType: packageDateType ?? this.packageDateType,
      openedAt: openedAt ?? this.openedAt,
      estimatedShelfLifeEnd:
          estimatedShelfLifeEnd ?? this.estimatedShelfLifeEnd,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      latestEvaluation: latestEvaluation ?? this.latestEvaluation,
      version: version ?? this.version,
      createdBy: createdBy,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isLocalOnly: isLocalOnly ?? this.isLocalOnly,
    );
  }
}

class InventoryTransaction {
  const InventoryTransaction({
    required this.id,
    required this.householdId,
    required this.inventoryItemId,
    this.itemName,
    required this.transactionType,
    required this.quantityDelta,
    required this.quantityBefore,
    required this.quantityAfter,
    required this.unit,
    this.reason,
    this.notes,
    required this.actorUserId,
    this.idempotencyKey,
    required this.occurredAt,
    required this.createdAt,
  });

  final String id;
  final String householdId;
  final String inventoryItemId;
  final String? itemName;
  final TransactionType transactionType;
  final double quantityDelta;
  final double quantityBefore;
  final double quantityAfter;
  final String unit;
  final String? reason;
  final String? notes;
  final String actorUserId;
  final String? idempotencyKey;
  final DateTime occurredAt;
  final DateTime createdAt;

  factory InventoryTransaction.fromJson(Map<String, dynamic> json) {
    return InventoryTransaction(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      inventoryItemId: json['inventory_item_id'] as String,
      itemName: json['item_name'] as String?,
      transactionType:
          TransactionType.fromApi(json['transaction_type'] as String?),
      quantityDelta: (json['quantity_delta'] as num?)?.toDouble() ?? 0.0,
      quantityBefore: (json['quantity_before'] as num?)?.toDouble() ?? 0.0,
      quantityAfter: (json['quantity_after'] as num?)?.toDouble() ?? 0.0,
      unit: json['unit'] as String? ?? '',
      reason: json['reason'] as String?,
      notes: json['notes'] as String?,
      actorUserId: json['actor_user_id'] as String? ?? '',
      idempotencyKey: json['idempotency_key'] as String?,
      occurredAt: DateTime.tryParse(json['occurred_at'] as String? ?? '') ??
          DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class StockMutationResult {
  const StockMutationResult({
    required this.item,
    required this.transaction,
  });

  final InventoryItem item;
  final InventoryTransaction transaction;

  factory StockMutationResult.fromJson(Map<String, dynamic> json) {
    return StockMutationResult(
      item: InventoryItem.fromJson(json['item'] as Map<String, dynamic>),
      transaction: InventoryTransaction.fromJson(
          json['transaction'] as Map<String, dynamic>),
    );
  }
}

class PrioritySummaryCounts {
  const PrioritySummaryCounts({
    this.urgentAttention = 0,
    this.consumeSoon = 0,
    this.normal = 0,
    this.unknown = 0,
    this.unevaluated = 0,
  });

  final int urgentAttention;
  final int consumeSoon;
  final int normal;
  final int unknown;
  final int unevaluated;

  int get totalUnknownOrUnevaluated => unknown + unevaluated;

  factory PrioritySummaryCounts.fromJson(Map<String, dynamic> json) {
    return PrioritySummaryCounts(
      urgentAttention: (json['urgent_attention'] as num?)?.toInt() ?? 0,
      consumeSoon: (json['consume_soon'] as num?)?.toInt() ?? 0,
      normal: (json['normal'] as num?)?.toInt() ?? 0,
      unknown: (json['unknown'] as num?)?.toInt() ?? 0,
      unevaluated: (json['unevaluated'] as num?)?.toInt() ?? 0,
    );
  }
}

class HouseholdExpiryPriorities {
  const HouseholdExpiryPriorities({
    required this.householdId,
    required this.summary,
    required this.urgentAttention,
    required this.consumeSoon,
    required this.normal,
    required this.unknown,
    required this.unevaluated,
  });

  final String householdId;
  final PrioritySummaryCounts summary;
  final List<InventoryItem> urgentAttention;
  final List<InventoryItem> consumeSoon;
  final List<InventoryItem> normal;
  final List<InventoryItem> unknown;
  final List<InventoryItem> unevaluated;

  factory HouseholdExpiryPriorities.fromJson(Map<String, dynamic> json) {
    List<InventoryItem> parseList(dynamic raw) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(InventoryItem.fromJson)
          .toList();
    }

    return HouseholdExpiryPriorities(
      householdId: json['household_id'] as String,
      summary: PrioritySummaryCounts.fromJson(
          json['summary'] as Map<String, dynamic>? ?? const {}),
      urgentAttention: parseList(json['urgent_attention']),
      consumeSoon: parseList(json['consume_soon']),
      normal: parseList(json['normal']),
      unknown: parseList(json['unknown']),
      unevaluated: parseList(json['unevaluated']),
    );
  }
}
