import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/enums.dart';
import '../../core/models/feature_models.dart';
import '../../core/models/inventory_models.dart';
import '../../core/providers/core_providers.dart';
import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import '../households/household_provider.dart';
import 'analytics_provider.dart';

/// Household & personal analytics + verified transaction history.
/// Accessible to ALL household members; clearly distinguishes verified ledger data
/// from incomplete/missing records and never fabricates metrics.
class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  int _tabIndex = 0; // 0 = Overview, 1 = Trends & Waste, 2 = History
  TransactionType? _historyTypeFilter;

  Future<void> _pickCustomRange(
    BuildContext context,
    AnalyticsNotifier notifier,
  ) async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2022),
      lastDate: now,
      initialDateRange: DateTimeRange(
        start: now.subtract(const Duration(days: 30)),
        end: now,
      ),
    );
    if (range != null) {
      final fmt = DateFormat('yyyy-MM-dd');
      await notifier.setPeriod(
        AnalyticsPeriod.custom,
        startDate: fmt.format(range.start),
        endDate: fmt.format(range.end),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final householdState = ref.watch(householdProvider);
    final activeHousehold = householdState.activeHousehold;
    final householdId = activeHousehold?.id ?? '';
    final syncState = ref.watch(syncControllerProvider);
    final textTheme = Theme.of(context).textTheme;

    if (householdId.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Analytics & History')),
        body: FreshlyEmptyState(
          icon: Icons.home_outlined,
          title: 'No active household',
          message:
              'Select or create a household to view inventory and waste analytics.',
          primaryLabel: 'Choose Household',
          onPrimary: () => context.go('/households'),
        ),
      );
    }

    final state = ref.watch(analyticsProvider(householdId));
    final notifier = ref.read(analyticsProvider(householdId).notifier);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Analytics & History'),
            if (activeHousehold != null)
              Text(activeHousehold.name, style: textTheme.bodySmall),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh analytics',
            onPressed: notifier.load,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: notifier.load,
        child: ListView(
          padding: const EdgeInsets.all(FreshlySpacing.s4),
          children: [
            FreshlySyncBanner(
              syncState: syncState,
              fromCache: state.fromCache,
              onSyncNow: () async {
                await ref
                    .read(syncControllerProvider.notifier)
                    .syncNow(householdId: householdId);
                await notifier.load();
              },
              onInspectQueue: () => context.push('/settings/sync-queue'),
            ),

            // Period selector
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: AnalyticsPeriod.values.map((p) {
                  final selected = state.period == p;
                  return Padding(
                    padding: const EdgeInsets.only(right: FreshlySpacing.s2),
                    child: ChoiceChip(
                      label: Text(
                        p == AnalyticsPeriod.custom &&
                                state.customStartDate != null &&
                                state.customEndDate != null
                            ? '${state.customStartDate} → ${state.customEndDate}'
                            : p.label,
                      ),
                      selected: selected,
                      onSelected: (_) {
                        if (p == AnalyticsPeriod.custom) {
                          _pickCustomRange(context, notifier);
                        } else {
                          notifier.setPeriod(p);
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: FreshlySpacing.s3),

            // View tabs
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  label: Text('Overview'),
                  icon: Icon(Icons.dashboard_outlined),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text('Trends'),
                  icon: Icon(Icons.trending_up),
                ),
                ButtonSegment(
                  value: 2,
                  label: Text('History'),
                  icon: Icon(Icons.receipt_long_outlined),
                ),
              ],
              selected: {_tabIndex},
              onSelectionChanged: (sel) =>
                  setState(() => _tabIndex = sel.first),
            ),
            const SizedBox(height: FreshlySpacing.s4),

            if (state.isLoading &&
                state.householdOverview == null &&
                state.activityTransactions.isEmpty)
              const Padding(
                padding: EdgeInsets.all(FreshlySpacing.s8),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_tabIndex == 0)
              _OverviewTab(state: state, onRetry: notifier.load)
            else if (_tabIndex == 1)
              _TrendsTab(state: state, onRetry: notifier.load)
            else
              _HistoryTab(
                transactions: state.activityTransactions,
                typeFilter: _historyTypeFilter,
                onFilterChanged: (t) => setState(() => _historyTypeFilter = t),
                onTapItem: (itemId) => context.push('/inventory/$itemId'),
              ),
          ],
        ),
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({
    required this.state,
    required this.onRetry,
  });

  final AnalyticsState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final overview = state.householdOverview;
    final personal = state.personalOverview;
    final textTheme = Theme.of(context).textTheme;

    if (overview == null) {
      return FreshlyErrorState(
        title: 'Analytics unavailable',
        message: state.errorMessage ??
            'Could not load household analytics for the selected period.',
        onRetry: onRetry,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DataCompletenessCard(completeness: overview.dataCompleteness),
        const SizedBox(height: FreshlySpacing.s4),

        const FreshlySectionHeader(
          title: 'Household Inventory Snapshot',
          subtitle: 'Verified active & depleted batch counts',
        ),
        const SizedBox(height: FreshlySpacing.s2),
        Row(
          children: [
            Expanded(
              child: _MetricTile(
                label: 'Active Batches',
                value: '${overview.activeItemCount}',
                sourceTag: 'Verified',
                color: FreshlyColors.primary,
              ),
            ),
            const SizedBox(width: FreshlySpacing.s2),
            Expanded(
              child: _MetricTile(
                label: 'Depleted Batches',
                value: '${overview.depletedItemCount}',
                sourceTag: 'Verified',
                color: FreshlyColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: FreshlySpacing.s3),

        // Priority distribution
        FreshlyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Expiry Priority Distribution',
                      style: textTheme.titleSmall,
                    ),
                  ),
                  const _SourcePill(
                    label: 'Rule Engine',
                    isEstimate: true,
                  ),
                ],
              ),
              const SizedBox(height: FreshlySpacing.s2),
              FreshlyMetadataRow(
                label: 'Urgent Attention',
                value: '${overview.priorityDistribution.urgentAttention}',
              ),
              FreshlyMetadataRow(
                label: 'Consume Soon',
                value: '${overview.priorityDistribution.consumeSoon}',
              ),
              FreshlyMetadataRow(
                label: 'Normal',
                value: '${overview.priorityDistribution.normal}',
              ),
              FreshlyMetadataRow(
                label: 'Unknown / Unevaluated',
                value:
                    '${overview.priorityDistribution.totalUnknownOrUnevaluated}',
              ),
            ],
          ),
        ),
        const SizedBox(height: FreshlySpacing.s4),

        // Verified Consumption vs Waste Totals (by Unit)
        _TotalsCard(
          title: 'Recorded Consumption',
          subtitle: '${overview.startDate} to ${overview.endDate}',
          totals: overview.consumptionTotals,
          emptyMessage: 'No consumption transactions recorded in this period.',
          valueColor: FreshlyColors.success,
        ),
        const SizedBox(height: FreshlySpacing.s3),
        _TotalsCard(
          title: 'Recorded Food Waste',
          subtitle: '${overview.startDate} to ${overview.endDate}',
          totals: overview.wasteTotals,
          emptyMessage: 'No waste transactions recorded in this period.',
          valueColor: FreshlyColors.error,
        ),
        const SizedBox(height: FreshlySpacing.s4),

        // Personal Overview
        if (personal != null) ...[
          const FreshlySectionHeader(
            title: 'Your Personal Activity',
            subtitle: 'Scoped to your recorded actions in this household',
          ),
          const SizedBox(height: FreshlySpacing.s2),
          FreshlyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Items Added',
                        style: textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      '${personal.itemsCreatedCount}',
                      style: FreshlyTypography.mono(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: FreshlyColors.primary,
                      ),
                    ),
                  ],
                ),
                if (personal.consumptionTotals.isNotEmpty) ...[
                  const Divider(),
                  Text('Consumed by You', style: textTheme.labelMedium),
                  const SizedBox(height: FreshlySpacing.s1),
                  ...personal.consumptionTotals.map(
                    (t) => FreshlyMetadataRow(
                      label: '${t.unit} (${t.transactionCount} tx)',
                      value: FreshlyFormatters.formatQuantity(
                        t.totalQuantity,
                        t.unit,
                      ),
                    ),
                  ),
                ],
                if (personal.wasteTotals.isNotEmpty) ...[
                  const Divider(),
                  Text('Discarded by You', style: textTheme.labelMedium),
                  const SizedBox(height: FreshlySpacing.s1),
                  ...personal.wasteTotals.map(
                    (t) => FreshlyMetadataRow(
                      label: '${t.unit} (${t.transactionCount} tx)',
                      value: FreshlyFormatters.formatQuantity(
                        t.totalQuantity,
                        t.unit,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: FreshlySpacing.s4),
        ],

        // Member Participation
        const FreshlySectionHeader(
          title: 'Household Member Participation',
          subtitle: 'Verified ledger transaction counts per member',
        ),
        const SizedBox(height: FreshlySpacing.s2),
        if (overview.memberParticipation.isEmpty)
          FreshlyCard(
            child: Text(
              'No member transactions recorded in this period.',
              style: textTheme.bodySmall,
            ),
          )
        else
          FreshlyCard(
            child: Column(
              children: overview.memberParticipation
                  .map(
                    (m) => FreshlyMetadataRow(
                      label: m.displayName,
                      value: '${m.transactionCount} action(s)',
                    ),
                  )
                  .toList(),
            ),
          ),
        const SizedBox(height: FreshlySpacing.s4),
        const FreshlyDisclaimerNote(
          text:
              'All consumption and waste metrics come strictly from verified inventory transactions. Missing records are not treated as zero waste, and unverified monetary savings are not fabricated.',
        ),
      ],
    );
  }
}

class _TrendsTab extends StatelessWidget {
  const _TrendsTab({
    required this.state,
    required this.onRetry,
  });

  final AnalyticsState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final consumption = state.consumptionAnalytics;
    final waste = state.wasteAnalytics;
    final textTheme = Theme.of(context).textTheme;

    if (consumption == null && waste == null) {
      return FreshlyErrorState(
        title: 'Trend data unavailable',
        message: state.errorMessage ?? 'Unable to load consumption and waste trends.',
        onRetry: onRetry,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (consumption != null) ...[
          _DataCompletenessCard(completeness: consumption.dataCompleteness),
          const SizedBox(height: FreshlySpacing.s4),
          const FreshlySectionHeader(
            title: 'Consumption Trend',
            subtitle: 'Verified recorded consumption by period',
          ),
          const SizedBox(height: FreshlySpacing.s2),
          if (consumption.series.isEmpty)
            FreshlyCard(
              child: Text(
                'No consumption trend data recorded for this period.',
                style: textTheme.bodySmall,
              ),
            )
          else
            FreshlyCard(
              child: Column(
                children: consumption.series
                    .map(
                      (bucket) => _TrendBucketRow(
                        bucket: bucket,
                        barColor: FreshlyColors.success,
                      ),
                    )
                    .toList(),
              ),
            ),
          const SizedBox(height: FreshlySpacing.s5),
        ],

        if (waste != null) ...[
          const FreshlySectionHeader(
            title: 'Waste by Reason',
            subtitle: 'Recorded discards categorized by documented reason',
          ),
          const SizedBox(height: FreshlySpacing.s2),
          if (waste.byReason.isEmpty)
            FreshlyCard(
              child: Text(
                'No waste records documented in this period.',
                style: textTheme.bodySmall,
              ),
            )
          else
            ...waste.byReason.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: FreshlySpacing.s2),
                child: FreshlyCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              entry.reason.label,
                              style: textTheme.titleSmall,
                            ),
                          ),
                          Text(
                            '${entry.transactionCount} event(s)',
                            style: FreshlyTypography.mono(fontSize: 12),
                          ),
                        ],
                      ),
                      if (entry.totals.isNotEmpty) ...[
                        const SizedBox(height: FreshlySpacing.s1),
                        Wrap(
                          spacing: FreshlySpacing.s2,
                          runSpacing: FreshlySpacing.s1,
                          children: entry.totals
                              .map(
                                (t) => Chip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    FreshlyFormatters.formatQuantity(
                                      t.totalQuantity,
                                      t.unit,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: FreshlySpacing.s4),
          const FreshlySectionHeader(
            title: 'Waste Trend',
            subtitle: 'Verified recorded discards by period',
          ),
          const SizedBox(height: FreshlySpacing.s2),
          if (waste.series.isEmpty)
            FreshlyCard(
              child: Text(
                'No waste trend buckets recorded for this period.',
                style: textTheme.bodySmall,
              ),
            )
          else
            FreshlyCard(
              child: Column(
                children: waste.series
                    .map(
                      (bucket) => _TrendBucketRow(
                        bucket: bucket,
                        barColor: FreshlyColors.error,
                      ),
                    )
                    .toList(),
              ),
            ),
        ],
      ],
    );
  }
}

class _HistoryTab extends StatelessWidget {
  const _HistoryTab({
    required this.transactions,
    required this.typeFilter,
    required this.onFilterChanged,
    required this.onTapItem,
  });

  final List<InventoryTransaction> transactions;
  final TransactionType? typeFilter;
  final ValueChanged<TransactionType?> onFilterChanged;
  final ValueChanged<String> onTapItem;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final filtered = typeFilter == null
        ? transactions
        : transactions.where((t) => t.transactionType == typeFilter).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('All Activity'),
                selected: typeFilter == null,
                onSelected: (_) => onFilterChanged(null),
              ),
              const SizedBox(width: FreshlySpacing.s2),
              ChoiceChip(
                label: const Text('Consumed'),
                selected: typeFilter == TransactionType.consumed,
                onSelected: (_) => onFilterChanged(TransactionType.consumed),
              ),
              const SizedBox(width: FreshlySpacing.s2),
              ChoiceChip(
                label: const Text('Wasted'),
                selected: typeFilter == TransactionType.wasted,
                onSelected: (_) => onFilterChanged(TransactionType.wasted),
              ),
            ],
          ),
        ),
        const SizedBox(height: FreshlySpacing.s3),
        if (filtered.isEmpty)
          const FreshlyEmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'No recorded transactions',
            message:
                'Consumption, waste, and stock adjustments will appear here once recorded.',
          )
        else
          ...filtered.map(
            (tx) => Padding(
              padding: const EdgeInsets.only(bottom: FreshlySpacing.s2),
              child: FreshlyCard(
                onTap: () => onTapItem(tx.inventoryItemId),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      tx.transactionType == TransactionType.consumed
                          ? Icons.restaurant_outlined
                          : tx.transactionType == TransactionType.wasted
                              ? Icons.delete_outline
                              : Icons.swap_vert_outlined,
                      color: tx.quantityDelta >= 0
                          ? FreshlyColors.success
                          : tx.transactionType == TransactionType.wasted
                              ? FreshlyColors.error
                              : FreshlyColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: FreshlySpacing.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tx.itemName ?? 'Inventory Item',
                            style: textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${tx.transactionType.label} • ${FreshlyFormatters.formatDateTime(tx.occurredAt)}',
                            style: textTheme.bodySmall,
                          ),
                          if (tx.reason != null && tx.reason!.isNotEmpty)
                            Text(
                              'Reason: ${tx.reason}',
                              style: textTheme.bodySmall,
                            ),
                          if (tx.notes != null && tx.notes!.isNotEmpty)
                            Text(tx.notes!, style: textTheme.bodySmall),
                        ],
                      ),
                    ),
                    const SizedBox(width: FreshlySpacing.s2),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${tx.quantityDelta >= 0 ? '+' : ''}${FreshlyFormatters.formatQuantity(tx.quantityDelta, tx.unit)}',
                          style: FreshlyTypography.mono(
                            fontWeight: FontWeight.w600,
                            color: tx.quantityDelta >= 0
                                ? FreshlyColors.success
                                : FreshlyColors.error,
                          ),
                        ),
                        Text(
                          '${tx.quantityBefore} → ${tx.quantityAfter}',
                          style: FreshlyTypography.mono(fontSize: 11),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DataCompletenessCard extends StatelessWidget {
  const _DataCompletenessCard({required this.completeness});

  final DataCompletenessInfo completeness;

  @override
  Widget build(BuildContext context) {
    final hasActivity = completeness.hasRecordedActivity;
    final isComplete = completeness.isComplete;

    final bg = !hasActivity
        ? FreshlyColors.infoSurface
        : isComplete
            ? FreshlyColors.successSurface
            : FreshlyColors.warningSurface;
    final border = !hasActivity
        ? FreshlyColors.infoBorder
        : isComplete
            ? FreshlyColors.successBorder
            : FreshlyColors.warningBorder;
    final fg = !hasActivity
        ? FreshlyColors.info
        : isComplete
            ? FreshlyColors.success
            : FreshlyColors.warningText;

    return FreshlyCard(
      backgroundColor: bg,
      borderColor: border,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isComplete ? Icons.verified_outlined : Icons.info_outline,
            color: fg,
            size: 20,
          ),
          const SizedBox(width: FreshlySpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  !hasActivity
                      ? 'No recorded activity in this range'
                      : isComplete
                          ? 'Verified ledger dataset'
                          : 'Partial dataset — missing records are not zero',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: fg,
                  ),
                ),
                if (completeness.notice != null &&
                    completeness.notice!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    completeness.notice!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: FreshlyColors.textPrimary,
                        ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.sourceTag,
    required this.color,
  });

  final String label;
  final String value;
  final String sourceTag;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return FreshlyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              _SourcePill(label: sourceTag, isEstimate: false),
            ],
          ),
          const SizedBox(height: FreshlySpacing.s2),
          Text(
            value,
            style: TextStyle(
              fontFamily: FreshlyTypography.displayFont,
              fontFamilyFallback: FreshlyTypography.displayFallback,
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({
    required this.title,
    required this.subtitle,
    required this.totals,
    required this.emptyMessage,
    required this.valueColor,
  });

  final String title;
  final String subtitle;
  final List<UnitQuantityTotal> totals;
  final String emptyMessage;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return FreshlyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: textTheme.titleSmall),
                    Text(subtitle, style: textTheme.bodySmall),
                  ],
                ),
              ),
              const _SourcePill(label: 'Verified Ledger', isEstimate: false),
            ],
          ),
          const SizedBox(height: FreshlySpacing.s2),
          if (totals.isEmpty)
            Text(emptyMessage, style: textTheme.bodySmall)
          else
            ...totals.map(
              (t) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${t.unit} (${t.dimension.label} • ${t.transactionCount} tx)',
                        style: textTheme.bodySmall,
                      ),
                    ),
                    Text(
                      FreshlyFormatters.formatQuantity(t.totalQuantity, t.unit),
                      style: FreshlyTypography.mono(
                        color: valueColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TrendBucketRow extends StatelessWidget {
  const _TrendBucketRow({
    required this.bucket,
    required this.barColor,
  });

  final AnalyticsTrendBucket bucket;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final summary = bucket.totals.isEmpty
        ? 'No recorded events'
        : bucket.totals
            .map((t) => FreshlyFormatters.formatQuantity(t.totalQuantity, t.unit))
            .join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: FreshlySpacing.s2),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              bucket.label.isNotEmpty ? bucket.label : bucket.bucketKey,
              style: FreshlyTypography.mono(fontSize: 12),
            ),
          ),
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(right: FreshlySpacing.s2),
            decoration: BoxDecoration(
              color: bucket.totals.isEmpty ? FreshlyColors.border : barColor,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Text(
              summary,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: FreshlyColors.textPrimary,
                  ),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

class _SourcePill extends StatelessWidget {
  const _SourcePill({
    required this.label,
    required this.isEstimate,
  });

  final String label;
  final bool isEstimate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isEstimate
            ? FreshlyColors.infoSurface
            : FreshlyColors.successSurface,
        borderRadius: FreshlyRadii.controlSmRadius,
        border: Border.all(
          color: isEstimate
              ? FreshlyColors.infoBorder
              : FreshlyColors.successBorder,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: isEstimate ? FreshlyColors.info : FreshlyColors.success,
        ),
      ),
    );
  }
}
