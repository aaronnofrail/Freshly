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
                  subtitle:
                      Text('${h.timezone} • ${h.myRole?.label ?? 'Member'}'),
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
      return FreshlyAtmosphericScaffold(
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
    final consumeSoonDots =
        summary.consumeSoon == 0 ? 0 : summary.consumeSoon.clamp(1, 5);

    return FreshlyAtmosphericScaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              user != null ? 'Hi, ${user.displayName}' : 'Freshly',
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: 2),
            InkWell(
              onTap: () => _showHouseholdSwitcher(context, ref),
              borderRadius: FreshlyRadii.pillRadius,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: FreshlySpacing.s2,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xCCFFFFFF),
                  borderRadius: FreshlyRadii.pillRadius,
                  border: Border.all(
                    color: FreshlyColors.glassBorder,
                    width: FreshlyElevation.borderWidth,
                  ),
                ),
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
                        style: textTheme.labelMedium?.copyWith(
                          color: FreshlyColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(
                      Icons.arrow_drop_down,
                      size: 16,
                      color: FreshlyColors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: FreshlySpacing.s3),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xE6FFFFFF),
                shape: BoxShape.circle,
                border: Border.all(
                  color: FreshlyColors.glassBorder,
                  width: FreshlyElevation.borderWidth,
                ),
              ),
              child: IconButton(
                tooltip: 'Notifications',
                onPressed: () => context.push('/notifications'),
                icon: Badge(
                  isLabelVisible: state.unreadNotificationCount > 0,
                  label: Text('${state.unreadNotificationCount}'),
                  child: const Icon(Icons.notifications_outlined),
                ),
              ),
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

            // Quick Actions Pill Strip
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FreshlyPillButton(
                    label: 'Scan',
                    icon: Icons.document_scanner_outlined,
                    variant: FreshlyButtonVariant.highlight,
                    compact: true,
                    trailingArrow: true,
                    onPressed: () => context.go('/scan'),
                  ),
                  const SizedBox(width: FreshlySpacing.s2),
                  FreshlyPillButton(
                    label: 'Add Item',
                    icon: Icons.add_circle_outline,
                    variant: FreshlyButtonVariant.primary,
                    compact: true,
                    onPressed: () => context.push('/inventory/new'),
                  ),
                  const SizedBox(width: FreshlySpacing.s2),
                  FreshlyPillButton(
                    label: 'Planner',
                    icon: Icons.event_note_outlined,
                    variant: FreshlyButtonVariant.secondary,
                    compact: true,
                    onPressed: () => context.go('/planner'),
                  ),
                  const SizedBox(width: FreshlySpacing.s2),
                  FreshlyPillButton(
                    label: 'Analytics',
                    icon: Icons.bar_chart_outlined,
                    variant: FreshlyButtonVariant.secondary,
                    compact: true,
                    onPressed: () => context.push('/analytics'),
                  ),
                ],
              ),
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
              FreshlyCard(
                variant: FreshlyCardVariant.glass,
                borderRadius: FreshlyRadii.heroRadius,
                child: FreshlyEmptyState(
                  icon: Icons.kitchen_outlined,
                  title: 'Your household inventory is empty',
                  message:
                      'Add food manually or scan a package label to track shelf life and reduce waste.',
                  primaryLabel: 'Add Item Manually',
                  onPrimary: () => context.push('/inventory/new'),
                  secondaryLabel: 'Scan Food Package',
                  onSecondary: () => context.go('/scan'),
                ),
              )
            else ...[
              // Botanical Bento 2x2 KPI Summary Grid
              const FreshlyEyebrow(
                'Daily Triage',
                color: FreshlyColors.primary,
              ),
              const SizedBox(height: FreshlySpacing.s1),
              const FreshlySectionHeader(title: 'Today’s Inventory Summary'),
              const SizedBox(height: FreshlySpacing.s3),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Urgent Attention -> highlight (#F2A65A)
                    Expanded(
                      child: FreshlyCard(
                        variant: FreshlyCardVariant.highlight,
                        onTap: () => context.go('/inventory'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Expanded(
                                  child: FreshlyEyebrow(
                                    'Urgent Attention',
                                    color: FreshlyColors.ink,
                                  ),
                                ),
                                Icon(
                                  Icons.warning_amber_rounded,
                                  size: 18,
                                  color: FreshlyColors.ink,
                                ),
                              ],
                            ),
                            const Spacer(),
                            const SizedBox(height: FreshlySpacing.s3),
                            FreshlyMetricText(
                              '${summary.urgentAttention}',
                              color: FreshlyColors.ink,
                            ),
                            const SizedBox(height: FreshlySpacing.s1),
                            Text(
                              'Review priority items',
                              style: textTheme.bodySmall?.copyWith(
                                color: FreshlyColors.ink,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: FreshlySpacing.s3),
                    // 2. Consume Soon -> solid white with FreshlyDotMeter
                    Expanded(
                      child: FreshlyCard(
                        variant: FreshlyCardVariant.solid,
                        onTap: () => context.go('/planner'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Expanded(
                                  child: FreshlyEyebrow('Consume Soon'),
                                ),
                                Icon(
                                  Icons.schedule,
                                  size: 18,
                                  color: FreshlyColors.warningText,
                                ),
                              ],
                            ),
                            const Spacer(),
                            const SizedBox(height: FreshlySpacing.s3),
                            FreshlyMetricText(
                              '${summary.consumeSoon}',
                              color: FreshlyColors.textPrimary,
                            ),
                            const SizedBox(height: FreshlySpacing.s2),
                            FreshlyDotMeter(
                              total: 5,
                              active: consumeSoonDots,
                              activeColor: FreshlyColors.warning,
                              semanticLabel:
                                  '${summary.consumeSoon} consume soon items',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: FreshlySpacing.s3),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 3. Active Inventory -> glass with inset white action
                    Expanded(
                      child: FreshlyCard(
                        variant: FreshlyCardVariant.glass,
                        onTap: () => context.go('/inventory'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Expanded(
                                  child: FreshlyEyebrow('Active Inventory'),
                                ),
                                Icon(
                                  Icons.inventory_2_outlined,
                                  size: 18,
                                  color: FreshlyColors.primary,
                                ),
                              ],
                            ),
                            const SizedBox(height: FreshlySpacing.s2),
                            FreshlyMetricText(
                              '${state.totalActiveItems}',
                              color: FreshlyColors.primary,
                            ),
                            const Spacer(),
                            const SizedBox(height: FreshlySpacing.s2),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: FreshlySpacing.s3,
                                vertical: FreshlySpacing.s2,
                              ),
                              decoration: BoxDecoration(
                                color: FreshlyColors.surface,
                                borderRadius: FreshlyRadii.insetRadius,
                                border: Border.all(
                                  color: FreshlyColors.border,
                                  width: FreshlyElevation.borderWidth,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Browse all',
                                      style: textTheme.labelMedium?.copyWith(
                                        color: FreshlyColors.ink,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const Icon(
                                    Icons.arrow_outward,
                                    size: 14,
                                    color: FreshlyColors.primary,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: FreshlySpacing.s3),
                    // 4. Unknown / Pending -> ink (#1E2823)
                    Expanded(
                      child: FreshlyCard(
                        variant: FreshlyCardVariant.ink,
                        onTap: () => context.go('/inventory'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Expanded(
                                  child: FreshlyEyebrow(
                                    'Unknown / Pending',
                                    color: FreshlyColors.inkSecondary,
                                  ),
                                ),
                                Icon(
                                  Icons.help_outline,
                                  size: 18,
                                  color: FreshlyColors.accent,
                                ),
                              ],
                            ),
                            const Spacer(),
                            const SizedBox(height: FreshlySpacing.s3),
                            FreshlyMetricText(
                              '${summary.totalUnknownOrUnevaluated}',
                              color: FreshlyColors.surface,
                            ),
                            const SizedBox(height: FreshlySpacing.s1),
                            Text(
                              'Needs date or rule',
                              style: textTheme.bodySmall?.copyWith(
                                color: FreshlyColors.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: FreshlySpacing.s6),

              // Priority Inventory
              const FreshlyEyebrow(
                'Priority Queue',
                color: FreshlyColors.primary,
              ),
              const SizedBox(height: FreshlySpacing.s1),
              FreshlySectionHeader(
                title: 'Needs Attention (${attentionItems.length})',
                subtitle: 'Prioritized by package date or shelf-life rule',
                actionLabel: 'All Items',
                onAction: () => context.go('/inventory'),
              ),
              const SizedBox(height: FreshlySpacing.s2),
              if (attentionItems.isEmpty)
                FreshlyCard(
                  variant: FreshlyCardVariant.glass,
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
                const FreshlyEyebrow(
                  'Meal Suggestions',
                  color: FreshlyColors.primary,
                ),
                const SizedBox(height: FreshlySpacing.s1),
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
                const FreshlyEyebrow(
                  'Recent Activity',
                  color: FreshlyColors.primary,
                ),
                const SizedBox(height: FreshlySpacing.s1),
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
