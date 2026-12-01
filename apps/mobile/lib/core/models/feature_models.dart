import 'enums.dart';
import 'household_models.dart';
import 'inventory_models.dart';

// ============================================================================
// Planner Models
// ============================================================================

class PlannerRecommendation {
  const PlannerRecommendation({
    required this.inventoryItemId,
    required this.itemName,
    this.categoryName,
    this.storageLocationName,
    required this.availableQuantity,
    required this.unit,
    required this.priority,
    this.dateBasis,
    this.evaluatedDate,
    required this.reason,
    required this.recommendedAction,
  });

  final String inventoryItemId;
  final String itemName;
  final String? categoryName;
  final String? storageLocationName;
  final double availableQuantity;
  final String unit;
  final ExpiryPriority priority;
  final DateBasis? dateBasis;
  final String? evaluatedDate;
  final String reason;
  final String recommendedAction;

  factory PlannerRecommendation.fromJson(Map<String, dynamic> json) {
    return PlannerRecommendation(
      inventoryItemId: json['inventory_item_id'] as String,
      itemName: json['item_name'] as String,
      categoryName: json['category_name'] as String?,
      storageLocationName: json['storage_location_name'] as String?,
      availableQuantity:
          (json['available_quantity'] as num?)?.toDouble() ?? 0.0,
      unit: json['unit'] as String? ?? 'piece',
      priority: ExpiryPriority.fromApi(json['priority'] as String?),
      dateBasis: json['date_basis'] != null
          ? DateBasis.fromApi(json['date_basis'] as String?)
          : null,
      evaluatedDate: json['evaluated_date'] as String?,
      reason: json['reason'] as String? ?? '',
      recommendedAction: json['recommended_action'] as String? ??
          'Prioritize for consumption and confirm via consumption record once used.',
    );
  }
}

class PlannerRecommendationsPayload {
  const PlannerRecommendationsPayload({
    required this.householdId,
    required this.recommendations,
    required this.disclaimer,
  });

  final String householdId;
  final List<PlannerRecommendation> recommendations;
  final String disclaimer;

  factory PlannerRecommendationsPayload.fromJson(Map<String, dynamic> json) {
    final recs = json['recommendations'];
    return PlannerRecommendationsPayload(
      householdId: json['household_id'] as String,
      recommendations: recs is List
          ? recs
              .whereType<Map<String, dynamic>>()
              .map(PlannerRecommendation.fromJson)
              .toList()
          : const [],
      disclaimer: json['disclaimer'] as String? ??
          'Recommendations do not automatically modify inventory. Record consumption explicitly after use.',
    );
  }
}

// ============================================================================
// AI Scanner Models
// ============================================================================

class ScanCandidate {
  const ScanCandidate({
    required this.id,
    required this.suggestedName,
    this.suggestedCategory,
    this.suggestedCategoryId,
    this.suggestedBrand,
    this.suggestedQuantity,
    this.suggestedUnit,
    this.suggestedPackageDate,
    this.suggestedPackageDateType,
    required this.confidence,
    required this.requiresReview,
    this.uncertainFields = const [],
    this.extractedText,
  });

  final String id;
  final String suggestedName;
  final String? suggestedCategory;
  final String? suggestedCategoryId;
  final String? suggestedBrand;
  final double? suggestedQuantity;
  final String? suggestedUnit;
  final String? suggestedPackageDate;
  final PackageDateType? suggestedPackageDateType;
  final double confidence;
  final bool requiresReview;
  final List<String> uncertainFields;
  final String? extractedText;

  factory ScanCandidate.fromJson(Map<String, dynamic> json) {
    final uncertainRaw = json['uncertain_fields'];
    return ScanCandidate(
      id: json['id'] as String,
      suggestedName: json['suggested_name'] as String? ?? '',
      suggestedCategory: json['suggested_category'] as String?,
      suggestedCategoryId: json['suggested_category_id'] as String?,
      suggestedBrand: json['suggested_brand'] as String?,
      suggestedQuantity: (json['suggested_quantity'] as num?)?.toDouble(),
      suggestedUnit: json['suggested_unit'] as String?,
      suggestedPackageDate: json['suggested_package_date'] as String?,
      suggestedPackageDateType: json['suggested_package_date_type'] != null
          ? PackageDateType.fromApi(json['suggested_package_date_type'] as String?)
          : null,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      requiresReview: json['requires_review'] as bool? ?? true,
      uncertainFields: uncertainRaw is List
          ? uncertainRaw.map((e) => e.toString()).toList()
          : const [],
      extractedText: json['extracted_text'] as String?,
    );
  }
}

class ScanSession {
  const ScanSession({
    required this.scanSessionId,
    required this.householdId,
    required this.requestedBy,
    required this.status,
    this.uploadUrl,
    this.imageUploaded = false,
    this.errorCode,
    required this.createdAt,
    required this.updatedAt,
  });

  final String scanSessionId;
  final String householdId;
  final String requestedBy;
  final ScanJobStatus status;
  final String? uploadUrl;
  final bool imageUploaded;
  final String? errorCode;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory ScanSession.fromJson(Map<String, dynamic> json) {
    return ScanSession(
      scanSessionId: json['scan_session_id'] as String,
      householdId: json['household_id'] as String? ?? '',
      requestedBy: json['requested_by'] as String? ?? '',
      status: ScanJobStatus.fromApi(json['status'] as String?),
      uploadUrl: json['upload_url'] as String?,
      imageUploaded: json['image_uploaded'] as bool? ?? false,
      errorCode: json['error_code'] as String?,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class ScanSessionDetail extends ScanSession {
  const ScanSessionDetail({
    required super.scanSessionId,
    required super.householdId,
    required super.requestedBy,
    required super.status,
    super.uploadUrl,
    super.imageUploaded,
    super.errorCode,
    required super.createdAt,
    required super.updatedAt,
    required this.candidates,
    this.confirmedInventoryItemId,
  });

  final List<ScanCandidate> candidates;
  final String? confirmedInventoryItemId;

  factory ScanSessionDetail.fromJson(Map<String, dynamic> json) {
    final rawCandidates = json['candidates'];
    return ScanSessionDetail(
      scanSessionId: json['scan_session_id'] as String,
      householdId: json['household_id'] as String? ?? '',
      requestedBy: json['requested_by'] as String? ?? '',
      status: ScanJobStatus.fromApi(json['status'] as String?),
      uploadUrl: json['upload_url'] as String?,
      imageUploaded: json['image_uploaded'] as bool? ?? false,
      errorCode: json['error_code'] as String?,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      candidates: rawCandidates is List
          ? rawCandidates
              .whereType<Map<String, dynamic>>()
              .map(ScanCandidate.fromJson)
              .toList()
          : const [],
      confirmedInventoryItemId: json['confirmed_inventory_item_id'] as String?,
    );
  }
}

class ConfirmScanResult {
  const ConfirmScanResult({
    required this.scanSession,
    required this.inventoryItem,
    required this.initialTransaction,
  });

  final ScanSession scanSession;
  final InventoryItem inventoryItem;
  final InventoryTransaction initialTransaction;

  factory ConfirmScanResult.fromJson(Map<String, dynamic> json) {
    return ConfirmScanResult(
      scanSession:
          ScanSession.fromJson(json['scan_session'] as Map<String, dynamic>),
      inventoryItem: InventoryItem.fromJson(
          json['inventory_item'] as Map<String, dynamic>),
      initialTransaction: InventoryTransaction.fromJson(
          json['initial_transaction'] as Map<String, dynamic>),
    );
  }
}

// ============================================================================
// Analytics Models
// ============================================================================

class UnitQuantityTotal {
  const UnitQuantityTotal({
    required this.unit,
    required this.dimension,
    required this.totalQuantity,
    this.transactionCount = 0,
  });

  final String unit;
  final UnitDimension dimension;
  final double totalQuantity;
  final int transactionCount;

  factory UnitQuantityTotal.fromJson(Map<String, dynamic> json) {
    return UnitQuantityTotal(
      unit: json['unit'] as String,
      dimension: UnitDimension.fromApi(json['dimension'] as String?),
      totalQuantity: (json['total_quantity'] as num?)?.toDouble() ?? 0.0,
      transactionCount: (json['transaction_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class DataCompletenessInfo {
  const DataCompletenessInfo({
    required this.isComplete,
    required this.hasRecordedActivity,
    this.notice,
  });

  final bool isComplete;
  final bool hasRecordedActivity;
  final String? notice;

  factory DataCompletenessInfo.fromJson(Map<String, dynamic> json) {
    return DataCompletenessInfo(
      isComplete: json['is_complete'] as bool? ?? false,
      hasRecordedActivity: json['has_recorded_activity'] as bool? ?? false,
      notice: json['notice'] as String?,
    );
  }
}

class MemberParticipation {
  const MemberParticipation({
    required this.userId,
    required this.displayName,
    required this.transactionCount,
  });

  final String userId;
  final String displayName;
  final int transactionCount;

  factory MemberParticipation.fromJson(Map<String, dynamic> json) {
    return MemberParticipation(
      userId: json['user_id'] as String,
      displayName: json['display_name'] as String? ?? 'Member',
      transactionCount: (json['transaction_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class HouseholdAnalyticsOverview {
  const HouseholdAnalyticsOverview({
    required this.householdId,
    required this.timezone,
    required this.period,
    required this.startDate,
    required this.endDate,
    required this.activeItemCount,
    required this.depletedItemCount,
    required this.priorityDistribution,
    required this.consumptionTotals,
    required this.wasteTotals,
    required this.memberParticipation,
    required this.dataCompleteness,
  });

  final String householdId;
  final String timezone;
  final AnalyticsPeriod period;
  final String startDate;
  final String endDate;
  final int activeItemCount;
  final int depletedItemCount;
  final PrioritySummaryCounts priorityDistribution;
  final List<UnitQuantityTotal> consumptionTotals;
  final List<UnitQuantityTotal> wasteTotals;
  final List<MemberParticipation> memberParticipation;
  final DataCompletenessInfo dataCompleteness;

  factory HouseholdAnalyticsOverview.fromJson(Map<String, dynamic> json) {
    List<T> parseList<T>(dynamic raw, T Function(Map<String, dynamic>) mapFn) {
      if (raw is! List) return const [];
      return raw.whereType<Map<String, dynamic>>().map(mapFn).toList();
    }

    return HouseholdAnalyticsOverview(
      householdId: json['household_id'] as String,
      timezone: json['timezone'] as String? ?? 'UTC',
      period: AnalyticsPeriod.fromApi(json['period'] as String?),
      startDate: json['start_date'] as String? ?? '',
      endDate: json['end_date'] as String? ?? '',
      activeItemCount: (json['active_item_count'] as num?)?.toInt() ?? 0,
      depletedItemCount: (json['depleted_item_count'] as num?)?.toInt() ?? 0,
      priorityDistribution: PrioritySummaryCounts.fromJson(
          json['priority_distribution'] as Map<String, dynamic>? ?? const {}),
      consumptionTotals:
          parseList(json['consumption_totals'], UnitQuantityTotal.fromJson),
      wasteTotals: parseList(json['waste_totals'], UnitQuantityTotal.fromJson),
      memberParticipation:
          parseList(json['member_participation'], MemberParticipation.fromJson),
      dataCompleteness: DataCompletenessInfo.fromJson(
          json['data_completeness'] as Map<String, dynamic>? ?? const {}),
    );
  }
}

class AnalyticsTrendBucket {
  const AnalyticsTrendBucket({
    required this.bucketKey,
    required this.label,
    required this.totals,
  });

  final String bucketKey;
  final String label;
  final List<UnitQuantityTotal> totals;

  factory AnalyticsTrendBucket.fromJson(Map<String, dynamic> json) {
    final rawTotals = json['totals'];
    return AnalyticsTrendBucket(
      bucketKey: json['bucket_key'] as String? ?? '',
      label: json['label'] as String? ?? '',
      totals: rawTotals is List
          ? rawTotals
              .whereType<Map<String, dynamic>>()
              .map(UnitQuantityTotal.fromJson)
              .toList()
          : const [],
    );
  }
}

class WasteReasonBreakdown {
  const WasteReasonBreakdown({
    required this.reason,
    required this.transactionCount,
    required this.totals,
  });

  final WasteReason reason;
  final int transactionCount;
  final List<UnitQuantityTotal> totals;

  factory WasteReasonBreakdown.fromJson(Map<String, dynamic> json) {
    final rawTotals = json['totals'];
    return WasteReasonBreakdown(
      reason: WasteReason.fromApi(json['reason'] as String?),
      transactionCount: (json['transaction_count'] as num?)?.toInt() ?? 0,
      totals: rawTotals is List
          ? rawTotals
              .whereType<Map<String, dynamic>>()
              .map(UnitQuantityTotal.fromJson)
              .toList()
          : const [],
    );
  }
}

class ConsumptionAnalytics {
  const ConsumptionAnalytics({
    required this.householdId,
    required this.period,
    required this.startDate,
    required this.endDate,
    required this.totals,
    required this.series,
    required this.dataCompleteness,
  });

  final String householdId;
  final AnalyticsPeriod period;
  final String startDate;
  final String endDate;
  final List<UnitQuantityTotal> totals;
  final List<AnalyticsTrendBucket> series;
  final DataCompletenessInfo dataCompleteness;

  factory ConsumptionAnalytics.fromJson(Map<String, dynamic> json) {
    return ConsumptionAnalytics(
      householdId: json['household_id'] as String,
      period: AnalyticsPeriod.fromApi(json['period'] as String?),
      startDate: json['start_date'] as String? ?? '',
      endDate: json['end_date'] as String? ?? '',
      totals: (json['totals'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(UnitQuantityTotal.fromJson)
          .toList(),
      series: (json['series'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AnalyticsTrendBucket.fromJson)
          .toList(),
      dataCompleteness: DataCompletenessInfo.fromJson(
          json['data_completeness'] as Map<String, dynamic>? ?? const {}),
    );
  }
}

class WasteAnalytics {
  const WasteAnalytics({
    required this.householdId,
    required this.period,
    required this.startDate,
    required this.endDate,
    required this.totals,
    required this.byReason,
    required this.series,
    required this.dataCompleteness,
  });

  final String householdId;
  final AnalyticsPeriod period;
  final String startDate;
  final String endDate;
  final List<UnitQuantityTotal> totals;
  final List<WasteReasonBreakdown> byReason;
  final List<AnalyticsTrendBucket> series;
  final DataCompletenessInfo dataCompleteness;

  factory WasteAnalytics.fromJson(Map<String, dynamic> json) {
    return WasteAnalytics(
      householdId: json['household_id'] as String,
      period: AnalyticsPeriod.fromApi(json['period'] as String?),
      startDate: json['start_date'] as String? ?? '',
      endDate: json['end_date'] as String? ?? '',
      totals: (json['totals'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(UnitQuantityTotal.fromJson)
          .toList(),
      byReason: (json['by_reason'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(WasteReasonBreakdown.fromJson)
          .toList(),
      series: (json['series'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AnalyticsTrendBucket.fromJson)
          .toList(),
      dataCompleteness: DataCompletenessInfo.fromJson(
          json['data_completeness'] as Map<String, dynamic>? ?? const {}),
    );
  }
}

class PersonalAnalyticsOverview {
  const PersonalAnalyticsOverview({
    required this.userId,
    this.householdId,
    required this.period,
    required this.startDate,
    required this.endDate,
    required this.itemsCreatedCount,
    required this.consumptionTotals,
    required this.wasteTotals,
    required this.dataCompleteness,
  });

  final String userId;
  final String? householdId;
  final AnalyticsPeriod period;
  final String startDate;
  final String endDate;
  final int itemsCreatedCount;
  final List<UnitQuantityTotal> consumptionTotals;
  final List<UnitQuantityTotal> wasteTotals;
  final DataCompletenessInfo dataCompleteness;

  factory PersonalAnalyticsOverview.fromJson(Map<String, dynamic> json) {
    return PersonalAnalyticsOverview(
      userId: json['user_id'] as String,
      householdId: json['household_id'] as String?,
      period: AnalyticsPeriod.fromApi(json['period'] as String?),
      startDate: json['start_date'] as String? ?? '',
      endDate: json['end_date'] as String? ?? '',
      itemsCreatedCount: (json['items_created_count'] as num?)?.toInt() ?? 0,
      consumptionTotals: (json['consumption_totals'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(UnitQuantityTotal.fromJson)
          .toList(),
      wasteTotals: (json['waste_totals'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(UnitQuantityTotal.fromJson)
          .toList(),
      dataCompleteness: DataCompletenessInfo.fromJson(
          json['data_completeness'] as Map<String, dynamic>? ?? const {}),
    );
  }
}

// ============================================================================
// Notification Models
// ============================================================================

class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    this.householdId,
    required this.notificationType,
    required this.title,
    required this.message,
    this.referenceType,
    this.referenceId,
    this.readAt,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String? householdId;
  final NotificationType notificationType;
  final String title;
  final String message;
  final String? referenceType;
  final String? referenceId;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isRead => readAt != null;

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      householdId: json['household_id'] as String?,
      notificationType:
          NotificationType.fromApi(json['notification_type'] as String?),
      title: json['title'] as String,
      message: json['message'] as String,
      referenceType: json['reference_type'] as String?,
      referenceId: json['reference_id'] as String?,
      readAt: json['read_at'] != null
          ? DateTime.tryParse(json['read_at'] as String)
          : null,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  AppNotification copyWith({DateTime? readAt}) {
    return AppNotification(
      id: id,
      userId: userId,
      householdId: householdId,
      notificationType: notificationType,
      title: title,
      message: message,
      referenceType: referenceType,
      referenceId: referenceId,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
    );
  }
}

class NotificationPreferences {
  const NotificationPreferences({
    required this.userId,
    required this.pushEnabled,
    required this.inAppEnabled,
    required this.expiryAttentionEnabled,
    required this.householdActivityEnabled,
    required this.scanCompletedEnabled,
    required this.reminderLeadDays,
    this.quietHoursStart,
    this.quietHoursEnd,
    required this.updatedAt,
  });

  final String userId;
  final bool pushEnabled;
  final bool inAppEnabled;
  final bool expiryAttentionEnabled;
  final bool householdActivityEnabled;
  final bool scanCompletedEnabled;
  final int reminderLeadDays;
  final String? quietHoursStart;
  final String? quietHoursEnd;
  final DateTime updatedAt;

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    return NotificationPreferences(
      userId: json['user_id'] as String? ?? '',
      pushEnabled: json['push_enabled'] as bool? ?? true,
      inAppEnabled: json['in_app_enabled'] as bool? ?? true,
      expiryAttentionEnabled:
          json['expiry_attention_enabled'] as bool? ?? true,
      householdActivityEnabled:
          json['household_activity_enabled'] as bool? ?? true,
      scanCompletedEnabled: json['scan_completed_enabled'] as bool? ?? true,
      reminderLeadDays: (json['reminder_lead_days'] as num?)?.toInt() ?? 3,
      quietHoursStart: json['quiet_hours_start'] as String?,
      quietHoursEnd: json['quiet_hours_end'] as String?,
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toUpdateJson() {
    return {
      'push_enabled': pushEnabled,
      'in_app_enabled': inAppEnabled,
      'expiry_attention_enabled': expiryAttentionEnabled,
      'household_activity_enabled': householdActivityEnabled,
      'scan_completed_enabled': scanCompletedEnabled,
      'reminder_lead_days': reminderLeadDays,
      'quiet_hours_start': quietHoursStart,
      'quiet_hours_end': quietHoursEnd,
    };
  }

  NotificationPreferences copyWith({
    bool? pushEnabled,
    bool? inAppEnabled,
    bool? expiryAttentionEnabled,
    bool? householdActivityEnabled,
    bool? scanCompletedEnabled,
    int? reminderLeadDays,
    String? quietHoursStart,
    String? quietHoursEnd,
    bool clearQuietHours = false,
  }) {
    return NotificationPreferences(
      userId: userId,
      pushEnabled: pushEnabled ?? this.pushEnabled,
      inAppEnabled: inAppEnabled ?? this.inAppEnabled,
      expiryAttentionEnabled:
          expiryAttentionEnabled ?? this.expiryAttentionEnabled,
      householdActivityEnabled:
          householdActivityEnabled ?? this.householdActivityEnabled,
      scanCompletedEnabled: scanCompletedEnabled ?? this.scanCompletedEnabled,
      reminderLeadDays: reminderLeadDays ?? this.reminderLeadDays,
      quietHoursStart:
          clearQuietHours ? null : (quietHoursStart ?? this.quietHoursStart),
      quietHoursEnd:
          clearQuietHours ? null : (quietHoursEnd ?? this.quietHoursEnd),
      updatedAt: updatedAt,
    );
  }
}

// ============================================================================
// Offline Sync Models
// ============================================================================

class SyncDevice {
  const SyncDevice({
    required this.id,
    required this.userId,
    required this.deviceIdentifier,
    required this.platform,
    this.lastSyncedAt,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String deviceIdentifier;
  final String platform;
  final DateTime? lastSyncedAt;
  final DateTime createdAt;

  factory SyncDevice.fromJson(Map<String, dynamic> json) {
    return SyncDevice(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      deviceIdentifier: json['device_identifier'] as String,
      platform: json['platform'] as String? ?? 'ANDROID',
      lastSyncedAt: json['last_synced_at'] != null
          ? DateTime.tryParse(json['last_synced_at'] as String)
          : null,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class SyncOperationResult {
  const SyncOperationResult({
    this.id,
    required this.idempotencyKey,
    required this.status,
    this.entityId,
    this.serverVersion,
    this.errorCode,
    this.errorMessage,
    this.serverResult,
    this.processedAt,
  });

  final String? id;
  final String idempotencyKey;
  final SyncOperationStatus status;
  final String? entityId;
  final int? serverVersion;
  final String? errorCode;
  final String? errorMessage;
  final Map<String, dynamic>? serverResult;
  final DateTime? processedAt;

  factory SyncOperationResult.fromJson(Map<String, dynamic> json) {
    return SyncOperationResult(
      id: json['id'] as String?,
      idempotencyKey: json['idempotency_key'] as String,
      status: SyncOperationStatus.fromApi(json['status'] as String?),
      entityId: json['entity_id'] as String?,
      serverVersion: (json['server_version'] as num?)?.toInt(),
      errorCode: json['error_code'] as String?,
      errorMessage: json['error_message'] as String?,
      serverResult: json['server_result'] is Map<String, dynamic>
          ? json['server_result'] as Map<String, dynamic>
          : null,
      processedAt: json['processed_at'] != null
          ? DateTime.tryParse(json['processed_at'] as String)
          : null,
    );
  }
}

class SyncBatchResult {
  const SyncBatchResult({
    required this.deviceId,
    required this.results,
    required this.serverTime,
  });

  final String deviceId;
  final List<SyncOperationResult> results;
  final DateTime serverTime;

  factory SyncBatchResult.fromJson(Map<String, dynamic> json) {
    final raw = json['results'];
    return SyncBatchResult(
      deviceId: json['device_id'] as String,
      results: raw is List
          ? raw
              .whereType<Map<String, dynamic>>()
              .map(SyncOperationResult.fromJson)
              .toList()
          : const [],
      serverTime: DateTime.tryParse(json['server_time'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class SyncChangesPayload {
  const SyncChangesPayload({
    required this.serverTime,
    required this.nextCursor,
    required this.hasMore,
    required this.households,
    required this.storageLocations,
    required this.inventoryItems,
    required this.inventoryTransactions,
    required this.expiryEvaluations,
  });

  final DateTime serverTime;
  final String nextCursor;
  final bool hasMore;
  final List<Household> households;
  final List<StorageLocation> storageLocations;
  final List<InventoryItem> inventoryItems;
  final List<InventoryTransaction> inventoryTransactions;
  final List<ExpiryEvaluation> expiryEvaluations;

  factory SyncChangesPayload.fromJson(Map<String, dynamic> json) {
    List<T> parse<T>(dynamic raw, T Function(Map<String, dynamic>) fn) {
      if (raw is! List) return const [];
      return raw.whereType<Map<String, dynamic>>().map(fn).toList();
    }

    return SyncChangesPayload(
      serverTime: DateTime.tryParse(json['server_time'] as String? ?? '') ??
          DateTime.now().toUtc(),
      nextCursor: json['next_cursor'] as String? ?? '',
      hasMore: json['has_more'] as bool? ?? false,
      households: parse(json['households'], Household.fromJson),
      storageLocations:
          parse(json['storage_locations'], StorageLocation.fromJson),
      inventoryItems: parse(json['inventory_items'], InventoryItem.fromJson),
      inventoryTransactions:
          parse(json['inventory_transactions'], InventoryTransaction.fromJson),
      expiryEvaluations:
          parse(json['expiry_evaluations'], ExpiryEvaluation.fromJson),
    );
  }
}

class PendingOperation {
  const PendingOperation({
    this.id,
    required this.idempotencyKey,
    required this.householdId,
    required this.deviceId,
    required this.operationType,
    required this.entityType,
    this.entityId,
    this.baseVersion,
    required this.clientTimestamp,
    required this.payload,
    required this.status,
    this.errorCode,
    this.errorMessage,
    this.serverResult,
    this.retryCount = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String idempotencyKey;
  final String householdId;
  final String deviceId;
  final SyncOperationType operationType;
  final String entityType;
  final String? entityId;
  final int? baseVersion;
  final DateTime clientTimestamp;
  final Map<String, dynamic> payload;
  final SyncOperationStatus status;
  final String? errorCode;
  final String? errorMessage;
  final Map<String, dynamic>? serverResult;
  final int retryCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, dynamic> toSyncApiInput() {
    return {
      'idempotency_key': idempotencyKey,
      'household_id': householdId,
      'operation_type': operationType.apiValue,
      'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (baseVersion != null) 'base_version': baseVersion,
      'client_timestamp': clientTimestamp.toUtc().toIso8601String(),
      'payload': payload,
    };
  }
}
