import '../core/models/auth_models.dart';
import '../core/models/enums.dart';
import '../core/models/feature_models.dart';
import '../core/models/household_models.dart';
import '../core/models/inventory_models.dart';
import '../core/network/freshly_repositories.dart';
import '../core/storage/freshly_database.dart';
import '../core/sync/sync_service.dart';
import 'preview_fixtures.dart';
import 'preview_session.dart';

class PreviewAuthRepository extends AuthRepository {
  PreviewAuthRepository(super.api);

  @override
  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async =>
      _response(previewUser.copyWith());

  @override
  Future<AuthResponse> register({
    required String email,
    required String password,
    required String displayName,
  }) async =>
      _response(previewUser.copyWith());

  @override
  Future<String> forgotPassword({required String email}) async =>
      'Preview mode: password reset is not sent.';

  @override
  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async =>
      'Preview mode: password reset is not applied.';

  static AuthResponse _response(User user) => AuthResponse(
        accessToken: 'preview-access-token',
        refreshToken: 'preview-refresh-token',
        tokenType: 'Bearer',
        expiresIn: 3600,
        user: user,
      );
}

class PreviewHouseholdRepository extends HouseholdRepository {
  PreviewHouseholdRepository(
    super.api,
    super.database,
    this.session,
  );

  final PreviewSessionNotifier session;
  final List<HouseholdMember> _members = [
    HouseholdMember(
      id: 'preview-membership-owner',
      householdId: previewHouseholdId,
      userId: previewUserId,
      displayName: previewUser.displayName,
      email: previewUser.email,
      role: HouseholdRole.owner,
      membershipStatus: MembershipStatus.active,
      joinedAt: DateTime.utc(2026, 1, 1),
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    ),
  ];
  final List<HouseholdInvitation> _invitations = [];

  @override
  Future<({List<Household> households, bool fromCache})> listHouseholds({
    HouseholdStatus? status,
  }) async =>
      (
        households: session.snapshot.households
            .where((household) => status == null || household.status == status)
            .toList(),
        fromCache: false,
      );

  @override
  Future<Household> getHousehold(String id) async =>
      session.snapshot.households.firstWhere((household) => household.id == id);

  @override
  Future<Household> createHousehold({
    required String name,
    String timezone = 'UTC',
  }) async {
    final now = DateTime.utc(2026, 12, 2);
    final household = Household(
      id: 'preview-household-${session.snapshot.households.length + 1}',
      name: name.trim(),
      timezone: timezone,
      createdBy: previewUserId,
      status: HouseholdStatus.active,
      myRole: HouseholdRole.owner,
      memberCount: 1,
      createdAt: now,
      updatedAt: now,
    );
    session.upsertHousehold(household);
    return household;
  }

  @override
  Future<Household> updateHousehold(
    String id, {
    String? name,
    String? timezone,
  }) async {
    final current = await getHousehold(id);
    final updated = Household(
      id: current.id,
      name: name?.trim() ?? current.name,
      timezone: timezone ?? current.timezone,
      createdBy: current.createdBy,
      status: current.status,
      myRole: current.myRole,
      memberCount: current.memberCount,
      createdAt: current.createdAt,
      updatedAt: DateTime.utc(2026, 12, 2),
      deletedAt: current.deletedAt,
    );
    session.upsertHousehold(updated);
    return updated;
  }

  @override
  Future<List<HouseholdMember>> listMembers(String householdId) async =>
      _members.where((member) => member.householdId == householdId).toList();

  @override
  Future<HouseholdMember> updateMemberRole({
    required String householdId,
    required String userId,
    required HouseholdRole role,
  }) async {
    final index = _members.indexWhere((member) => member.userId == userId);
    final current = _members[index];
    final updated = HouseholdMember(
      id: current.id,
      householdId: current.householdId,
      userId: current.userId,
      displayName: current.displayName,
      email: current.email,
      avatarUrl: current.avatarUrl,
      role: role,
      membershipStatus: current.membershipStatus,
      joinedAt: current.joinedAt,
      createdAt: current.createdAt,
      updatedAt: DateTime.utc(2026, 12, 2),
    );
    _members[index] = updated;
    return updated;
  }

  @override
  Future<void> removeMember({
    required String householdId,
    required String userId,
  }) async {
    _members.removeWhere(
      (member) => member.householdId == householdId && member.userId == userId,
    );
  }

  @override
  Future<Household> archiveHousehold(String householdId) async {
    final current = await getHousehold(householdId);
    final archived = Household(
      id: current.id,
      name: current.name,
      timezone: current.timezone,
      createdBy: current.createdBy,
      status: HouseholdStatus.archived,
      myRole: current.myRole,
      memberCount: current.memberCount,
      createdAt: current.createdAt,
      updatedAt: DateTime.utc(2026, 12, 2),
    );
    session.upsertHousehold(archived);
    return archived;
  }

  @override
  Future<List<HouseholdInvitation>> listInvitations(String householdId) async =>
      _invitations
          .where((invitation) => invitation.householdId == householdId)
          .toList();

  @override
  Future<HouseholdInvitation> createInvitation({
    required String householdId,
    required String invitedEmail,
    HouseholdRole role = HouseholdRole.member,
  }) async {
    final now = DateTime.utc(2026, 12, 2);
    final invitation = HouseholdInvitation(
      id: 'preview-invitation-${invitedEmail.hashCode}',
      householdId: householdId,
      invitedEmail: invitedEmail,
      invitedBy: previewUserId,
      role: role,
      status: InvitationStatus.pending,
      expiresAt: now.add(const Duration(days: 7)),
      createdAt: now,
    );
    _invitations.insert(0, invitation);
    return invitation;
  }

  @override
  Future<void> revokeInvitation({
    required String householdId,
    required String invitationId,
  }) async {
    _invitations.removeWhere(
      (invitation) =>
          invitation.householdId == householdId &&
          invitation.id == invitationId,
    );
  }

  @override
  Future<HouseholdMember> acceptInvitation(String token) async =>
      _members.first;
}

class PreviewCatalogRepository extends CatalogRepository {
  PreviewCatalogRepository(
    super.api,
    super.database,
    this.session,
  );

  final PreviewSessionNotifier session;

  @override
  Future<List<FoodCategory>> listCategories() async => previewFoodCategories;

  @override
  Future<List<MeasurementUnit>> listUnits() async => previewMeasurementUnits;

  @override
  Future<List<StorageLocation>> listStorageLocations(
    String householdId,
  ) async =>
      previewStorageLocations
          .where((location) => location.householdId == householdId)
          .toList();
}

class PreviewInventoryRepository extends InventoryRepository {
  PreviewInventoryRepository(
    super.api,
    super.database,
    super.syncService,
    this.session,
  );

  final PreviewSessionNotifier session;
  final List<InventoryTransaction> _transactions = [];
  final Map<String, List<ExpiryEvaluation>> _evaluations = {};

  List<InventoryItem> _items(String householdId) =>
      session.snapshot.inventoryItems
          .where((item) => item.householdId == householdId)
          .toList();

  @override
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
    var items = _items(householdId);
    if (search?.trim().isNotEmpty == true) {
      final query = search!.trim().toLowerCase();
      items = items
          .where((item) => item.name.toLowerCase().contains(query))
          .toList();
    }
    if (categoryId != null) {
      items = items.where((item) => item.categoryId == categoryId).toList();
    }
    if (storageLocationId != null) {
      items = items
          .where((item) => item.storageLocationId == storageLocationId)
          .toList();
    }
    if (priority != null) {
      items = items.where((item) => item.priority == priority).toList();
    }
    if (status != null) {
      items = items.where((item) => item.status == status).toList();
    }
    return (items: items.take(limit).toList(), fromCache: false);
  }

  @override
  Future<({InventoryItem item, bool fromCache})> getInventoryItem(
    String itemId,
  ) async =>
      (
        item: session.snapshot.inventoryItems
            .firstWhere((item) => item.id == itemId),
        fromCache: false,
      );

  @override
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
    final now = DateTime.utc(2026, 12, 2);
    final item = InventoryItem(
      id: 'preview-item-${session.snapshot.inventoryItems.length + 1}',
      householdId: householdId,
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
      notes: notes,
      status: InventoryStatus.active,
      priority: ExpiryPriority.unknown,
      version: 1,
      createdBy: actorUserId,
      createdAt: now,
      updatedAt: now,
      isLocalOnly: true,
    );
    session.upsertInventoryItem(item);
    return (item: item, queuedOffline: false);
  }

  @override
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
    final updated = current.copyWith(
      name: name.trim(),
      categoryId: categoryId,
      categoryName: categoryName,
      storageLocationId: storageLocationId,
      storageLocationName: storageLocationName,
      storageCondition: storageCondition,
      purchaseDate: purchaseDate,
      packageDate: packageDate,
      packageDateType: packageDateType,
      openedAt: openedAt,
      notes: notes,
      version: current.version + 1,
      updatedAt: DateTime.utc(2026, 12, 2),
    );
    session.upsertInventoryItem(updated);
    return (item: updated, queuedOffline: false);
  }

  @override
  Future<({bool queuedOffline})> archiveItem(InventoryItem item) async {
    session
        .upsertInventoryItem(item.copyWith(status: InventoryStatus.archived));
    return (queuedOffline: false);
  }

  @override
  Future<({InventoryItem item, bool queuedOffline})> restoreItem(
    InventoryItem item,
  ) async {
    final restored = item.copyWith(
      status:
          item.quantity > 0 ? InventoryStatus.active : InventoryStatus.depleted,
    );
    session.upsertInventoryItem(restored);
    return (item: restored, queuedOffline: false);
  }

  Future<({InventoryItem item, bool queuedOffline})> _recordStockChange({
    required InventoryItem item,
    required String actorUserId,
    required double quantity,
    required TransactionType type,
    WasteReason? reason,
    String? notes,
  }) async {
    final after = (item.quantity - quantity).clamp(0.0, double.infinity);
    final now = DateTime.utc(2026, 12, 2);
    final updated = item.copyWith(
      quantity: after,
      status: after == 0 ? InventoryStatus.depleted : item.status,
      version: item.version + 1,
      updatedAt: now,
    );
    session.upsertInventoryItem(updated);
    _transactions.add(
      InventoryTransaction(
        id: 'preview-transaction-${_transactions.length + 1}',
        householdId: item.householdId,
        inventoryItemId: item.id,
        itemName: item.name,
        transactionType: type,
        quantityDelta: -quantity,
        quantityBefore: item.quantity,
        quantityAfter: after,
        unit: item.unit,
        reason: reason?.apiValue,
        notes: notes,
        actorUserId: actorUserId,
        idempotencyKey: 'preview-key-${_transactions.length + 1}',
        occurredAt: now,
        createdAt: now,
      ),
    );
    return (item: updated, queuedOffline: false);
  }

  @override
  Future<({InventoryItem item, bool queuedOffline})> recordConsumption({
    required InventoryItem item,
    required String actorUserId,
    required double quantity,
    String? notes,
  }) =>
      _recordStockChange(
        item: item,
        actorUserId: actorUserId,
        quantity: quantity,
        type: TransactionType.consumed,
        notes: notes,
      );

  @override
  Future<({InventoryItem item, bool queuedOffline})> recordWaste({
    required InventoryItem item,
    required String actorUserId,
    required double quantity,
    required WasteReason reason,
    String? notes,
  }) =>
      _recordStockChange(
        item: item,
        actorUserId: actorUserId,
        quantity: quantity,
        type: TransactionType.wasted,
        reason: reason,
        notes: notes,
      );

  @override
  Future<({InventoryItem item, bool queuedOffline})> adjustStock({
    required InventoryItem item,
    required String actorUserId,
    required TransactionType transactionType,
    required double quantityDelta,
    String? reason,
    String? notes,
  }) async {
    final after =
        (item.quantity + quantityDelta).clamp(0.0, double.infinity);
    final now = DateTime.utc(2026, 12, 2);
    final updated = item.copyWith(
      quantity: after,
      status: after == 0 ? InventoryStatus.depleted : InventoryStatus.active,
      version: item.version + 1,
      updatedAt: now,
    );
    session.upsertInventoryItem(updated);
    _transactions.add(
      InventoryTransaction(
        id: 'preview-transaction-${_transactions.length + 1}',
        householdId: item.householdId,
        inventoryItemId: item.id,
        itemName: item.name,
        transactionType: transactionType,
        quantityDelta: quantityDelta,
        quantityBefore: item.quantity,
        quantityAfter: after,
        unit: item.unit,
        reason: reason,
        notes: notes,
        actorUserId: actorUserId,
        idempotencyKey: 'preview-key-${_transactions.length + 1}',
        occurredAt: now,
        createdAt: now,
      ),
    );
    return (item: updated, queuedOffline: false);
  }

  @override
  Future<List<InventoryTransaction>> listItemTransactions(
          String itemId) async =>
      _transactions
          .where((transaction) => transaction.inventoryItemId == itemId)
          .toList();

  @override
  Future<({List<InventoryTransaction> items, bool fromCache})>
      listConsumptionHistory(
    String householdId, {
    String? startDate,
    String? endDate,
  }) async =>
          (
            items: _transactions
                .where((transaction) =>
                    transaction.householdId == householdId &&
                    transaction.transactionType == TransactionType.consumed)
                .toList(),
            fromCache: false,
          );

  @override
  Future<({List<InventoryTransaction> items, bool fromCache})> listWasteHistory(
    String householdId, {
    String? startDate,
    String? endDate,
    WasteReason? reason,
  }) async =>
      (
        items: _transactions
            .where((transaction) =>
                transaction.householdId == householdId &&
                transaction.transactionType == TransactionType.wasted)
            .toList(),
        fromCache: false,
      );

  @override
  Future<({HouseholdExpiryPriorities priorities, bool fromCache})>
      getExpiryPriorities(String householdId) async {
    final items = _items(householdId)
        .where((item) => item.status == InventoryStatus.active)
        .toList();
    List<InventoryItem> withPriority(ExpiryPriority priority) =>
        items.where((item) => item.priority == priority).toList();
    final urgent = withPriority(ExpiryPriority.urgentAttention);
    final soon = withPriority(ExpiryPriority.consumeSoon);
    final normal = withPriority(ExpiryPriority.normal);
    final unknown = withPriority(ExpiryPriority.unknown);
    final priorities = HouseholdExpiryPriorities(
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
    );
    return (priorities: priorities, fromCache: false);
  }

  @override
  Future<ExpiryEvaluation> triggerExpiryEvaluation(String itemId) async {
    final item =
        session.snapshot.inventoryItems.firstWhere((item) => item.id == itemId);
    final evaluation = ExpiryEvaluation(
      id: 'preview-evaluation-$itemId',
      householdId: item.householdId,
      inventoryItemId: item.id,
      evaluationStatus: EvaluationStatus.unknown,
      priority: ExpiryPriority.unknown,
      dateBasis: DateBasis.none,
      explanation:
          'Web Preview does not evaluate expiry dates; this is sample information only.',
      missingInformation: const ['Expiry evaluation is disabled in preview.'],
      evaluatedAt: DateTime.utc(2026, 12, 2),
    );
    _evaluations.putIfAbsent(itemId, () => []).insert(0, evaluation);
    session.upsertInventoryItem(
      item.copyWith(
        priority: ExpiryPriority.unknown,
        latestEvaluation: evaluation,
      ),
    );
    return evaluation;
  }

  @override
  Future<List<ExpiryEvaluation>> listExpiryEvaluations(String itemId) async =>
      _evaluations[itemId] ?? const [];
}

class PreviewPlannerRepository extends PlannerRepository {
  PreviewPlannerRepository(super.api, this.session);

  final PreviewSessionNotifier session;

  @override
  Future<PlannerRecommendationsPayload> getRecommendations(
    String householdId, {
    int limit = 25,
    String? categoryId,
    String? storageLocationId,
  }) async {
    final recommendations = session.snapshot.inventoryItems
        .where((item) =>
            item.householdId == householdId &&
            item.status == InventoryStatus.active &&
            (categoryId == null || item.categoryId == categoryId) &&
            (storageLocationId == null ||
                item.storageLocationId == storageLocationId))
        .take(limit)
        .map(
          (item) => PlannerRecommendation(
            inventoryItemId: item.id,
            itemName: item.name,
            categoryName: item.categoryName,
            storageLocationName: item.storageLocationName,
            availableQuantity: item.quantity,
            unit: item.unit,
            priority: item.priority,
            reason: 'Prioritize items already in your household inventory.',
            recommendedAction:
                'Use this item soon and record consumption when finished.',
          ),
        )
        .toList();
    return PlannerRecommendationsPayload(
      householdId: householdId,
      recommendations: recommendations,
      disclaimer:
          'Preview suggestions use local sample data and do not assess food safety.',
    );
  }
}

class PreviewAnalyticsRepository extends AnalyticsRepository {
  PreviewAnalyticsRepository(super.api, this.session);

  final PreviewSessionNotifier session;

  @override
  Future<HouseholdAnalyticsOverview> getHouseholdOverview({
    required String householdId,
    required AnalyticsPeriod period,
    String? startDate,
    String? endDate,
  }) async {
    final items = session.snapshot.inventoryItems
        .where((item) => item.householdId == householdId)
        .toList();
    return HouseholdAnalyticsOverview(
      householdId: householdId,
      timezone: 'UTC',
      period: period,
      startDate: startDate ?? '2026-12-01',
      endDate: endDate ?? '2026-12-02',
      activeItemCount:
          items.where((item) => item.status == InventoryStatus.active).length,
      depletedItemCount:
          items.where((item) => item.status == InventoryStatus.depleted).length,
      priorityDistribution: PrioritySummaryCounts(
        urgentAttention: items
            .where((item) => item.priority == ExpiryPriority.urgentAttention)
            .length,
        consumeSoon: items
            .where((item) => item.priority == ExpiryPriority.consumeSoon)
            .length,
        normal: items
            .where((item) => item.priority == ExpiryPriority.normal)
            .length,
        unknown: items
            .where((item) => item.priority == ExpiryPriority.unknown)
            .length,
      ),
      consumptionTotals: const [],
      wasteTotals: const [],
      memberParticipation: const [],
      dataCompleteness: const DataCompletenessInfo(
        isComplete: true,
        hasRecordedActivity: false,
        notice: 'Preview analytics are based on local sample data.',
      ),
    );
  }

  @override
  Future<ConsumptionAnalytics> getConsumptionAnalytics({
    required String householdId,
    required AnalyticsPeriod period,
    String? startDate,
    String? endDate,
    String groupBy = 'day',
  }) async =>
      ConsumptionAnalytics(
        householdId: householdId,
        period: period,
        startDate: startDate ?? '2026-12-01',
        endDate: endDate ?? '2026-12-02',
        totals: const [],
        series: const [],
        dataCompleteness: const DataCompletenessInfo(
          isComplete: true,
          hasRecordedActivity: false,
        ),
      );

  @override
  Future<WasteAnalytics> getWasteAnalytics({
    required String householdId,
    required AnalyticsPeriod period,
    String? startDate,
    String? endDate,
    String groupBy = 'reason',
  }) async =>
      WasteAnalytics(
        householdId: householdId,
        period: period,
        startDate: startDate ?? '2026-12-01',
        endDate: endDate ?? '2026-12-02',
        totals: const [],
        byReason: const [],
        series: const [],
        dataCompleteness: const DataCompletenessInfo(
          isComplete: true,
          hasRecordedActivity: false,
        ),
      );

  @override
  Future<PersonalAnalyticsOverview> getPersonalOverview({
    required AnalyticsPeriod period,
    String? householdId,
    String? startDate,
    String? endDate,
  }) async =>
      PersonalAnalyticsOverview(
        userId: previewUserId,
        householdId: householdId,
        period: period,
        startDate: startDate ?? '2026-12-01',
        endDate: endDate ?? '2026-12-02',
        itemsCreatedCount: session.snapshot.inventoryItems.length,
        consumptionTotals: const [],
        wasteTotals: const [],
        dataCompleteness: const DataCompletenessInfo(
          isComplete: true,
          hasRecordedActivity: false,
        ),
      );
}

class PreviewNotificationRepository extends NotificationRepository {
  PreviewNotificationRepository(
    super.api,
    super.database,
    this.session,
  );

  final PreviewSessionNotifier session;
  late NotificationPreferences _preferences = NotificationPreferences(
    userId: previewUserId,
    pushEnabled: false,
    inAppEnabled: true,
    expiryAttentionEnabled: true,
    householdActivityEnabled: true,
    scanCompletedEnabled: false,
    reminderLeadDays: 3,
    updatedAt: DateTime.utc(2026, 12, 2),
  );

  @override
  Future<({List<AppNotification> items, bool fromCache})> listNotifications({
    String? householdId,
    bool unreadOnly = false,
  }) async =>
      (
        items: session.snapshot.notifications
            .where((notification) =>
                (householdId == null ||
                    notification.householdId == householdId) &&
                (!unreadOnly || !notification.isRead))
            .toList(),
        fromCache: false,
      );

  @override
  Future<AppNotification> markRead(String notificationId) async {
    session.markNotificationRead(notificationId);
    return session.snapshot.notifications
        .firstWhere((notification) => notification.id == notificationId);
  }

  @override
  Future<int> markAllRead({String? householdId}) async {
    final unread = session.snapshot.notifications
        .where((notification) =>
            (householdId == null || notification.householdId == householdId) &&
            !notification.isRead)
        .toList();
    for (final notification in unread) {
      session.markNotificationRead(notification.id);
    }
    return unread.length;
  }

  @override
  Future<NotificationPreferences> getPreferences() async => _preferences;

  @override
  Future<NotificationPreferences> updatePreferences(
    NotificationPreferences prefs,
  ) async {
    _preferences = prefs;
    return prefs;
  }
}

class PreviewFreshlyDatabase extends FreshlyDatabase {
  @override
  Future<List<InventoryTransaction>> getHouseholdTransactions(
    String householdId, {
    TransactionType? transactionType,
  }) async =>
      const [];
}

class PreviewSyncService extends SyncService {
  PreviewSyncService({
    required super.apiClient,
    required super.database,
    required super.tokenStorage,
  });

  @override
  Future<SyncStateSnapshot> inspectQueue({
    String? householdId,
    bool isOnline = true,
    bool isSyncing = false,
    String? lastError,
  }) async =>
      SyncStateSnapshot(
        isOnline: isOnline,
        isSyncing: isSyncing,
        lastError: lastError,
      );

  @override
  Future<SyncStateSnapshot> syncNow({String? householdId}) async =>
      const SyncStateSnapshot();

  @override
  Future<void> retryOperation(String idempotencyKey) async {}

  @override
  Future<void> dismissOperation(String idempotencyKey) async {}
}
