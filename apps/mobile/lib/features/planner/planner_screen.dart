import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/enums.dart';
import '../../core/models/feature_models.dart';
import '../../core/models/household_models.dart';
import '../../core/providers/core_providers.dart';
import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import '../households/household_provider.dart';
import 'planner_provider.dart';

/// Inventory-based consumption recommendations planner.
/// Explains rule reasoning, separates package date from estimated shelf life,
/// and never mutates inventory without explicit user confirmation.
class PlannerScreen extends ConsumerWidget {
  const PlannerScreen({super.key});

  Future<void> _showConfirmConsumptionSheet(
    BuildContext context,
    WidgetRef ref,
    String householdId,
    PlannerRecommendation rec,
  ) async {
    final qtyCtrl = TextEditingController(
      text: rec.availableQuantity >= 1
          ? '1'
          : rec.availableQuantity.toString(),
    );
    final notesCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.fromLTRB(
          FreshlySpacing.s5,
          FreshlySpacing.s5,
          FreshlySpacing.s5,
          MediaQuery.of(sheetCtx).viewInsets.bottom + FreshlySpacing.s5,
        ),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Confirm Consumption',
                style: Theme.of(sheetCtx).textTheme.titleLarge,
              ),
              const SizedBox(height: FreshlySpacing.s1),
              Text(
                '${rec.itemName} • Available: ${FreshlyFormatters.formatQuantity(rec.availableQuantity, rec.unit)}',
                style: Theme.of(sheetCtx).textTheme.bodySmall,
              ),
              const SizedBox(height: FreshlySpacing.s4),
              TextFormField(
                controller: qtyCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Quantity Consumed (${rec.unit})',
                ),
                validator: (v) {
                  final parsed = double.tryParse(v?.trim() ?? '');
                  if (parsed == null || parsed <= 0) {
                    return 'Enter a quantity greater than 0.';
                  }
                  if (parsed > rec.availableQuantity) {
                    return 'Cannot exceed available quantity (${rec.availableQuantity}).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: FreshlySpacing.s3),
              TextFormField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  hintText: 'e.g. Cooked for dinner',
                ),
              ),
              const SizedBox(height: FreshlySpacing.s4),
              ElevatedButton.icon(
                onPressed: () {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.of(sheetCtx).pop(true);
                  }
                },
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Record Consumption'),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true) {
      final qty = double.parse(qtyCtrl.text.trim());
      final res = await ref
          .read(plannerProvider(householdId).notifier)
          .confirmConsumption(
            inventoryItemId: rec.inventoryItemId,
            quantity: qty,
            notes: notesCtrl.text,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.ok
                  ? (res.queuedOffline
                      ? 'Consumption saved offline — queued for sync.'
                      : 'Consumption recorded for ${rec.itemName}.')
                  : (res.error ?? 'Could not record consumption.'),
            ),
          ),
        );
      }
    }
    qtyCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final householdState = ref.watch(householdProvider);
    final activeHousehold = householdState.activeHousehold;
    final householdId = activeHousehold?.id ?? '';
    final syncState = ref.watch(syncControllerProvider);
    final textTheme = Theme.of(context).textTheme;

    if (householdId.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Planner')),
        body: FreshlyEmptyState(
          icon: Icons.home_outlined,
          title: 'No active household',
          message:
              'Select or create a household to view consumption recommendations.',
          primaryLabel: 'Choose Household',
          onPrimary: () => context.go('/households'),
        ),
      );
    }

    final state = ref.watch(plannerProvider(householdId));
    final notifier = ref.read(plannerProvider(householdId).notifier);
    final categories =
        ref.watch(foodCategoriesProvider).valueOrNull ?? const <FoodCategory>[];
    final locations =
        ref.watch(storageLocationsProvider(householdId)).valueOrNull ??
            const <StorageLocation>[];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Consumption Planner'),
            if (activeHousehold != null)
              Text(activeHousehold.name, style: textTheme.bodySmall),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh recommendations',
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
              onSyncNow: () async {
                await ref
                    .read(syncControllerProvider.notifier)
                    .syncNow(householdId: householdId);
                await notifier.load();
              },
              onInspectQueue: () => context.push('/settings/sync-queue'),
            ),
            FreshlyDisclaimerNote(text: state.disclaimer),
            const SizedBox(height: FreshlySpacing.s4),

            // Category & Storage Location filters
            if (categories.isNotEmpty || locations.isNotEmpty) ...[
              Row(
                children: [
                  if (categories.isNotEmpty)
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        value: categories.any((c) => c.id == state.categoryId)
                            ? state.categoryId
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: FreshlySpacing.s3,
                            vertical: FreshlySpacing.s2,
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All categories'),
                          ),
                          ...categories.map(
                            (c) => DropdownMenuItem<String?>(
                              value: c.id,
                              child: Text(
                                c.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) => notifier.setFilters(
                          categoryId: v,
                          clearCategory: v == null,
                        ),
                      ),
                    ),
                  if (categories.isNotEmpty && locations.isNotEmpty)
                    const SizedBox(width: FreshlySpacing.s3),
                  if (locations.isNotEmpty)
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        value: locations
                                .any((l) => l.id == state.storageLocationId)
                            ? state.storageLocationId
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Storage',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: FreshlySpacing.s3,
                            vertical: FreshlySpacing.s2,
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All locations'),
                          ),
                          ...locations.map(
                            (l) => DropdownMenuItem<String?>(
                              value: l.id,
                              child: Text(
                                l.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) => notifier.setFilters(
                          storageLocationId: v,
                          clearStorageLocation: v == null,
                        ),
                      ),
                    ),
                ],
              ),
              if (state.hasActiveFilters)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: notifier.resetFilters,
                    child: const Text('Clear Filters'),
                  ),
                ),
              const SizedBox(height: FreshlySpacing.s3),
            ],

            if (state.isLoading && state.recommendations.isEmpty)
              const Padding(
                padding: EdgeInsets.all(FreshlySpacing.s8),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state.errorMessage != null &&
                state.recommendations.isEmpty)
              FreshlyErrorState(
                message: state.errorMessage!,
                onRetry: notifier.load,
              )
            else if (state.recommendations.isEmpty)
              FreshlyEmptyState(
                icon: Icons.event_available_outlined,
                title: state.hasActiveFilters
                    ? 'No matching recommendations'
                    : 'No priority recommendations right now',
                message: state.hasActiveFilters
                    ? 'Try clearing your category or storage filters.'
                    : 'Add active food items or review your inventory to receive consumption suggestions.',
                primaryLabel: state.hasActiveFilters
                    ? 'Clear Filters'
                    : 'Open Inventory',
                onPrimary: state.hasActiveFilters
                    ? notifier.resetFilters
                    : () => context.go('/inventory'),
                secondaryLabel: 'Add Item',
                onSecondary: () => context.push('/inventory/new'),
              )
            else ...[
              FreshlySectionHeader(
                title:
                    'Recommended to Use (${state.recommendations.length})',
                subtitle:
                    'Sorted by rule-based priority — confirm consumption only after using an item.',
              ),
              const SizedBox(height: FreshlySpacing.s3),
              ...state.recommendations.map(
                (rec) => Padding(
                  padding: const EdgeInsets.only(bottom: FreshlySpacing.s3),
                  child: _RecommendationCard(
                    recommendation: rec,
                    isMutating: state.isMutating,
                    onOpenDetail: () =>
                        context.push('/inventory/${rec.inventoryItemId}'),
                    onRecordConsumption: () => _showConfirmConsumptionSheet(
                      context,
                      ref,
                      householdId,
                      rec,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.recommendation,
    required this.isMutating,
    required this.onOpenDetail,
    required this.onRecordConsumption,
  });

  final PlannerRecommendation recommendation;
  final bool isMutating;
  final VoidCallback onOpenDetail;
  final VoidCallback onRecordConsumption;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final basis = recommendation.dateBasis ?? DateBasis.none;
    final basisLabel = FreshlyFormatters.dateBasisSourceLabel(basis);
    final isPackageDate = basis == DateBasis.packageDate;

    return FreshlyCard(
      onTap: onOpenDetail,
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
                    Text(
                      recommendation.itemName,
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        FreshlyFormatters.formatQuantity(
                          recommendation.availableQuantity,
                          recommendation.unit,
                        ),
                        if (recommendation.categoryName != null)
                          recommendation.categoryName!,
                        if (recommendation.storageLocationName != null)
                          recommendation.storageLocationName!,
                      ].join(' • '),
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: FreshlySpacing.s2),
              FreshlyStatusBadge(
                statusCode: recommendation.priority.apiValue,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: FreshlySpacing.s3),
          // Separate Package Date vs Estimated Shelf-Life signal basis clearly
          FreshlyMetadataRow(
            label: isPackageDate
                ? 'Package Date'
                : 'Estimated Shelf-Life Target',
            value: FreshlyFormatters.formatDateString(
              recommendation.evaluatedDate,
            ),
            badgeText: basisLabel,
          ),
          const SizedBox(height: FreshlySpacing.s2),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(FreshlySpacing.s3),
            decoration: BoxDecoration(
              color: FreshlyColors.surfaceMuted,
              borderRadius: FreshlyRadii.controlSmRadius,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Why prioritized',
                  style: textTheme.labelMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  recommendation.reason,
                  style: textTheme.bodySmall?.copyWith(
                    color: FreshlyColors.textPrimary,
                  ),
                ),
                const SizedBox(height: FreshlySpacing.s2),
                Text(
                  recommendation.recommendedAction,
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: FreshlySpacing.s3),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onOpenDetail,
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Item Detail'),
                ),
              ),
              const SizedBox(width: FreshlySpacing.s2),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isMutating ||
                          recommendation.availableQuantity <= 0
                      ? null
                      : onRecordConsumption,
                  icon: const Icon(Icons.restaurant_outlined, size: 16),
                  label: const Text('Record Used'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
