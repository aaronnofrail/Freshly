import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/enums.dart';
import '../../core/models/feature_models.dart';
import '../../core/models/inventory_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/freshly_repositories.dart';
import '../../core/providers/core_providers.dart';
import '../../core/storage/freshly_database.dart';
import '../../core/sync/sync_provider.dart';

class AnalyticsState {
  const AnalyticsState({
    this.period = AnalyticsPeriod.d30,
    this.customStartDate,
    this.customEndDate,
    this.householdOverview,
    this.personalOverview,
    this.consumptionAnalytics,
    this.wasteAnalytics,
    this.activityTransactions = const [],
    this.fromCache = false,
    this.isLoading = false,
    this.errorMessage,
  });

  final AnalyticsPeriod period;
  final String? customStartDate;
  final String? customEndDate;
  final HouseholdAnalyticsOverview? householdOverview;
  final PersonalAnalyticsOverview? personalOverview;
  final ConsumptionAnalytics? consumptionAnalytics;
  final WasteAnalytics? wasteAnalytics;
  final List<InventoryTransaction> activityTransactions;
  final bool fromCache;
  final bool isLoading;
  final String? errorMessage;

  AnalyticsState copyWith({
    AnalyticsPeriod? period,
    String? customStartDate,
    String? customEndDate,
    bool clearCustomDates = false,
    HouseholdAnalyticsOverview? householdOverview,
    PersonalAnalyticsOverview? personalOverview,
    ConsumptionAnalytics? consumptionAnalytics,
    WasteAnalytics? wasteAnalytics,
    List<InventoryTransaction>? activityTransactions,
    bool? fromCache,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AnalyticsState(
      period: period ?? this.period,
      customStartDate:
          clearCustomDates ? null : (customStartDate ?? this.customStartDate),
      customEndDate:
          clearCustomDates ? null : (customEndDate ?? this.customEndDate),
      householdOverview: householdOverview ?? this.householdOverview,
      personalOverview: personalOverview ?? this.personalOverview,
      consumptionAnalytics: consumptionAnalytics ?? this.consumptionAnalytics,
      wasteAnalytics: wasteAnalytics ?? this.wasteAnalytics,
      activityTransactions: activityTransactions ?? this.activityTransactions,
      fromCache: fromCache ?? this.fromCache,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AnalyticsNotifier extends StateNotifier<AnalyticsState> {
  AnalyticsNotifier({
    required this.householdId,
    required AnalyticsRepository analyticsRepository,
    required InventoryRepository inventoryRepository,
    required FreshlyDatabase database,
    required SyncController syncController,
  })  : _analyticsRepo = analyticsRepository,
        _inventoryRepo = inventoryRepository,
        _db = database,
        _sync = syncController,
        super(const AnalyticsState()) {
    load();
  }

  final String householdId;
  final AnalyticsRepository _analyticsRepo;
  final InventoryRepository _inventoryRepo;
  final FreshlyDatabase _db;
  final SyncController _sync;

  Future<void> setPeriod(
    AnalyticsPeriod period, {
    String? startDate,
    String? endDate,
  }) async {
    state = state.copyWith(
      period: period,
      customStartDate: startDate,
      customEndDate: endDate,
      clearCustomDates: period != AnalyticsPeriod.custom,
    );
    await load();
  }

  Future<void> load() async {
    if (householdId.isEmpty) {
      state = const AnalyticsState();
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);

    final period = state.period;
    final startDate =
        period == AnalyticsPeriod.custom ? state.customStartDate : null;
    final endDate =
        period == AnalyticsPeriod.custom ? state.customEndDate : null;

    if (period == AnalyticsPeriod.custom &&
        (startDate == null || endDate == null)) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Select both start and end dates for a custom range.',
      );
      return;
    }

    HouseholdAnalyticsOverview? overview = state.householdOverview;
    PersonalAnalyticsOverview? personal = state.personalOverview;
    ConsumptionAnalytics? consumption = state.consumptionAnalytics;
    WasteAnalytics? waste = state.wasteAnalytics;
    String? analyticsError;
    var anyNetworkError = false;

    try {
      final results = await Future.wait<Object?>([
        _analyticsRepo.getHouseholdOverview(
          householdId: householdId,
          period: period,
          startDate: startDate,
          endDate: endDate,
        ),
        _analyticsRepo.getPersonalOverview(
          period: period,
          householdId: householdId,
          startDate: startDate,
          endDate: endDate,
        ),
        _analyticsRepo.getConsumptionAnalytics(
          householdId: householdId,
          period: period,
          startDate: startDate,
          endDate: endDate,
          groupBy: 'day',
        ),
        _analyticsRepo.getWasteAnalytics(
          householdId: householdId,
          period: period,
          startDate: startDate,
          endDate: endDate,
          groupBy: 'reason',
        ),
      ]);
      overview = results[0] as HouseholdAnalyticsOverview?;
      personal = results[1] as PersonalAnalyticsOverview?;
      consumption = results[2] as ConsumptionAnalytics?;
      waste = results[3] as WasteAnalytics?;
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        anyNetworkError = true;
      } else {
        analyticsError = e.message;
      }
    }

    // Load recorded household transaction/activity history (with offline fallback).
    var mergedTxs = <InventoryTransaction>[];
    var historyFromCache = false;
    try {
      final consumedRes = await _inventoryRepo.listConsumptionHistory(
        householdId,
        startDate: startDate,
        endDate: endDate,
      );
      final wastedRes = await _inventoryRepo.listWasteHistory(
        householdId,
        startDate: startDate,
        endDate: endDate,
      );
      historyFromCache = consumedRes.fromCache || wastedRes.fromCache;
      if (historyFromCache) {
        anyNetworkError = true;
        mergedTxs = await _db.getHouseholdTransactions(householdId);
      } else {
        final cachedAll = await _db.getHouseholdTransactions(householdId);
        final byId = <String, InventoryTransaction>{
          for (final tx in cachedAll) tx.id: tx,
          for (final tx in consumedRes.items) tx.id: tx,
          for (final tx in wastedRes.items) tx.id: tx,
        };
        mergedTxs = byId.values.toList()
          ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      }
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        anyNetworkError = true;
        historyFromCache = true;
        mergedTxs = await _db.getHouseholdTransactions(householdId);
      } else {
        analyticsError ??= e.message;
      }
    }

    if (anyNetworkError) {
      _sync.markOffline();
    } else if (analyticsError == null) {
      _sync.markOnline();
    }

    state = state.copyWith(
      householdOverview: overview,
      personalOverview: personal,
      consumptionAnalytics: consumption,
      wasteAnalytics: waste,
      activityTransactions: mergedTxs,
      fromCache: anyNetworkError || historyFromCache,
      isLoading: false,
      errorMessage: analyticsError ??
          (anyNetworkError && overview == null
              ? 'Server analytics require an internet connection. Cached transaction history is shown in the History tab.'
              : null),
    );
  }
}

final analyticsProvider = StateNotifierProvider.autoDispose
    .family<AnalyticsNotifier, AnalyticsState, String>((ref, householdId) {
  return AnalyticsNotifier(
    householdId: householdId,
    analyticsRepository: ref.watch(analyticsRepositoryProvider),
    inventoryRepository: ref.watch(inventoryRepositoryProvider),
    database: ref.watch(freshlyDatabaseProvider),
    syncController: ref.watch(syncControllerProvider.notifier),
  );
});
