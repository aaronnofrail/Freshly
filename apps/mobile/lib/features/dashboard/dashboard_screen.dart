import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/enums.dart';
import '../../core/models/inventory_models.dart';
import '../../core/providers/core_providers.dart';
import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import '../auth/auth_provider.dart';
import '../households/household_provider.dart';
import 'dashboard_provider.dart';

/// Home dashboard answering "What needs my attention today?" for the active household.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Future<void> _showHouseholdSwitcher(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final householdState = ref.read(householdProvider);
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(FreshlySpacing.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FreshlySectionHeader(
                title: 'Switch Household',
                actionLabel: 'Manage',
                onAction: () {
                  Navigator.of(sheetCtx).pop();
                  context.push('/households');
                },
              ),
              const SizedBox(height: FreshlySpacing.s3),
              ...householdState.households.map((h) {
                final active = h.id == householdState.activeHouseholdId;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    active ? Icons.check_circle : Icons.home_outlined,
                    color: active
                        ? FreshlyColors.primary
                        : FreshlyColors.textSecondary,
                  ),
                  title: Text(h.name),
                  subtitle: Text('${h.timezone} • ${h.myRole?.label ?? 'Member'}'),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    if (!active) {
                      await ref
                          .read(householdProvider.notifier)
                          .selectHousehold(h.id);
                    }
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final householdState = ref.watch(householdProvider);
    final activeHousehold = householdState.activeHousehold;
    final householdId = activeHousehold?.id ?? '';
    final syncState = ref.watch(syncControllerProvider);
    final textTheme = Theme.of(context).textTheme;

    if (householdId.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Dashboard')),
        body: FreshlyEmptyState(
          icon: Icons.home_outlined,
          title: 'No active household',
          message: 'Select or create a household to view your food summary.',
          primaryLabel: 'Choose Household',
          onPrimary: () => context.go('/households'),
        ),
      );
    }

    final state = ref.watch(dashboardProvider(householdId));
    final notifier = ref.read(dashboardProvider(householdId).notifier);
    final summary = state.priorities?.summary ?? const PrioritySummaryCounts();
    final urgentItems = state.priorities?.urgentAttention ?? const [];
    final consumeSoonItems = state.priorities?.consumeSoon ?? const [];
    final attentionItems = [...urgentItems, ...consumeSoonItems];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              user != null ? 'Hi, ${user.displayName}' : 'Freshly',
              style: textTheme.titleLarge,
            ),
            InkWell(
              onTap: () => _showHouseholdSwitcher(context, ref),
              borderRadius: FreshlyRadii.controlSmRadius,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.home_outlined,
                    size: 14,
                    color: FreshlyColors.primary,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      activeHousehold?.name ?? 'Household',
                      style: textTheme.bodySmall?.copyWith(
                        color: FreshlyColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(
                    Icons.arrow_drop_down,
                    size: 18,
                    color: FreshlyColors.primary,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => context.push('/notifications'),
            icon: Badge(
              isLabelVisible: state.unreadNotificationCount > 0,
              label: Text('${state.unreadNotificationCount}'),
              child: const Icon(Icons.notifications_outlined),
            ),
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

            // Quick Actions
            Row(
              children: [
                Expanded(
                  child: _QuickActionButton(
                    icon: Icons.document_scanner_outlined,
                    label: 'Scan',
                    onTap: () => context.go('/scan'),
                  ),
                ),
                const SizedBox(width: FreshlySpacing.s2),
                Expanded(
                  child: _QuickActionButton(
                    icon: Icons.add_circle_outline,
                    label: 'Add Item',
                    onTap: () => context.push('/inventory/new'),
                  ),
                ),
                const SizedBox(width: FreshlySpacing.s2),
                Expanded(
                  child: _QuickActionButton(
                    icon: Icons.event_note_outlined,
                    label: 'Planner',
                    onTap: () => context.go('/planner'),
                  ),
                ),
                const SizedBox(width: FreshlySpacing.s2),
                Expanded(
                  child: _QuickActionButton(
                    icon: Icons.bar_chart_outlined,
                    label: 'Analytics',
                    onTap: () => context.push('/analytics'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: FreshlySpacing.s5),

            if (state.isLoading && state.priorities == null)
              const Padding(
                padding: EdgeInsets.all(FreshlySpacing.s8),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state.errorMessage != null && state.priorities == null)
              FreshlyErrorState(
                message: state.errorMessage!,
                onRetry: notifier.load,
              )
            else if (state.totalActiveItems == 0)
              FreshlyEmptyState(
                icon: Icons.kitchen_outlined,
                title: 'Your household inventory is empty',
                message:
                    'Add food manually or scan a package label to track shelf life and reduce waste.',
                primaryLabel: 'Add Item Manually',
                onPrimary: () => context.push('/inventory/new'),
                secondaryLabel: 'Scan Food Package',
                onSecondary: () => context.go('/scan'),
              )
            else ...[
              // Inventory Summary Grid
              const FreshlySectionHeader(title: 'Today’s Inventory Summary'),
              const SizedBox(height: FreshlySpacing.s2),
              Row(
                children: [
                  Expanded(
                    child: _SummaryMetricCard(
                      label: 'Urgent Attention',
                      count: summary.urgentAttention,
                      color: FreshlyColors.error,
                      surface: FreshlyColors.errorSurface,
                      border: FreshlyColors.errorBorder,
                      icon: Icons.warning_amber_rounded,
                    ),
                  ),
                  const SizedBox(width: FreshlySpacing.s2),
                  Expanded(
                    child: _SummaryMetricCard(
                      label: 'Consume Soon',
                      count: summary.consumeSoon,
                      color: FreshlyColors.warningText,
                      surface: FreshlyColors.warningSurface,
                      border: FreshlyColors.warningBorder,
                      icon: Icons.schedule,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: FreshlySpacing.s2),
              Row(
                children: [
                  Expanded(
                    child: _SummaryMetricCard(
                      label: 'Total Active',
                      count: state.totalActiveItems,
                      color: FreshlyColors.primary,
                      surface: FreshlyColors.primaryLight,
                      border: FreshlyColors.secondary,
                      icon: Icons.inventory_2_outlined,
                    ),
                  ),
                  const SizedBox(width: FreshlySpacing.s2),
                  Expanded(
                    child: _SummaryMetricCard(
                      label: 'Unknown / Unchecked',
                      count: summary.totalUnknownOrUnevaluated,
                      color: FreshlyColors.info,
                      surface: FreshlyColors.infoSurface,
                      border: FreshlyColors.infoBorder,
                      icon: Icons.help_outline,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: FreshlySpacing.s5),

              // Priority Inventory
              FreshlySectionHeader(
                title: 'Needs Attention (${attentionItems.length})',
                subtitle: 'Prioritized by package date or shelf-life rule',
                actionLabel: 'All Items',
                onAction: () => context.go('/inventory'),
              ),
              const SizedBox(height: FreshlySpacing.s2),
              if (attentionItems.isEmpty)
                FreshlyCard(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        color: FreshlyColors.success,
                      ),
                      const SizedBox(width: FreshlySpacing.s3),
                      Expanded(
                        child: Text(
                          'No urgent or consume-soon items right now.',
                          style: textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...attentionItems.take(5).map(
                      (item) => Padding(
                        padding:
                            const EdgeInsets.only(bottom: FreshlySpacing.s2),
                        child: _PriorityItemCard(
                          item: item,
                          onTap: () => context.push('/inventory/${item.id}'),
                        ),
                      ),
                    ),

              // Planner Preview
              if (state.recommendations.isNotEmpty) ...[
                const SizedBox(height: FreshlySpacing.s4),
                FreshlySectionHeader(
                  title: 'Planner Preview',
                  subtitle: 'Confirm consumption explicitly after use',
                  actionLabel: 'Open Planner',
                  onAction: () => context.go('/planner'),
                ),
                const SizedBox(height: FreshlySpacing.s2),
                ...state.recommendations.map(
                  (rec) => Padding(
                    padding: const EdgeInsets.only(bottom: FreshlySpacing.s2),
                    child: FreshlyCard(
                      onTap: () =>
                          context.push('/inventory/${rec.inventoryItemId}'),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(rec.itemName, style: textTheme.titleSmall),
                                const SizedBox(height: 2),
                                Text(
                                  rec.reason,
                                  style: textTheme.bodySmall,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: FreshlySpacing.s2),
                          FreshlyStatusBadge(
                            statusCode: rec.priority.apiValue,
                            compact: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],

              // Recently Added
              if (state.recentItems.isNotEmpty) ...[
                const SizedBox(height: FreshlySpacing.s4),
                FreshlySectionHeader(
                  title: 'Recently Added',
                  actionLabel: 'Inventory',
                  onAction: () => context.go('/inventory'),
                ),
                const SizedBox(height: FreshlySpacing.s2),
                ...state.recentItems.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: FreshlySpacing.s2),
                    child: FreshlyCard(
                      onTap: () => context.push('/inventory/${item.id}'),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.name, style: textTheme.titleSmall),
                                Text(
                                  '${FreshlyFormatters.formatQuantity(item.quantity, item.unit)}'
                                  '${item.storageLocationName != null ? ' • ${item.storageLocationName}' : ''}',
                                  style: textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          FreshlyStatusBadge(
                            statusCode: item.priority.apiValue,
                            compact: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],

            const SizedBox(height: FreshlySpacing.s4),
            const FreshlyDisclaimerNote(),
          ],
        ),
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FreshlyCard(
      padding: const EdgeInsets.symmetric(
        horizontal: FreshlySpacing.s2,
        vertical: FreshlySpacing.s3,
      ),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: FreshlyColors.primary, size: 22),
          const SizedBox(height: FreshlySpacing.s1),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: FreshlyColors.textPrimary,
                ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _SummaryMetricCard extends StatelessWidget {
  const _SummaryMetricCard({
    required this.label,
    required this.count,
    required this.color,
    required this.surface,
    required this.border,
    required this.icon,
  });

  final String label;
  final int count;
  final Color color;
  final Color surface;
  final Color border;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return FreshlyCard(
      backgroundColor: surface,
      borderColor: border,
      padding: const EdgeInsets.all(FreshlySpacing.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const Spacer(),
              Text(
                '$count',
                style: FreshlyTypography.mono(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: FreshlySpacing.s2),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                ),
          ),
        ],
      ),
    );
  }
}

class _PriorityItemCard extends StatelessWidget {
  const _PriorityItemCard({
    required this.item,
    required this.onTap,
  });

  final InventoryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final eval = item.latestEvaluation;
    final reasonText = eval?.explanation ??
        (item.packageDate != null
            ? '${item.packageDateType.label}: ${FreshlyFormatters.formatDateString(item.packageDate)}'
            : item.estimatedShelfLifeEnd != null
                ? 'Est. Shelf-Life: ${FreshlyFormatters.formatDateString(item.estimatedShelfLifeEnd)}'
                : 'Needs attention');

    return FreshlyCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '${FreshlyFormatters.formatQuantity(item.quantity, item.unit)}'
                      '${item.storageLocationName != null ? ' • ${item.storageLocationName}' : ''}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: FreshlySpacing.s2),
              FreshlyStatusBadge(
                statusCode: item.priority.apiValue,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: FreshlySpacing.s2),
          Text(
            reasonText,
            style: textTheme.bodySmall?.copyWith(
              color: FreshlyColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
