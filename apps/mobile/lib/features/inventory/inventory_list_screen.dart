import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/enums.dart';
import '../../core/models/inventory_models.dart';
import '../../core/providers/core_providers.dart';
import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import '../households/household_provider.dart';
import 'inventory_provider.dart';

/// Household inventory browser with search, status/storage/priority filters, and offline fallback.
class InventoryListScreen extends ConsumerStatefulWidget {
  const InventoryListScreen({super.key});

  @override
  ConsumerState<InventoryListScreen> createState() =>
      _InventoryListScreenState();
}

class _InventoryListScreenState extends ConsumerState<InventoryListScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final householdState = ref.watch(householdProvider);
    final household = householdState.activeHousehold;
    final householdId = household?.id ?? '';
    final syncState = ref.watch(syncControllerProvider);

    if (householdId.isEmpty) {
      return FreshlyAtmosphericScaffold(
        appBar: AppBar(title: const Text('Inventory')),
        body: FreshlyEmptyState(
          icon: Icons.home_outlined,
          title: 'No active household',
          message: 'Select or create a household to view food inventory.',
          primaryLabel: 'Choose Household',
          onPrimary: () => context.go('/households'),
        ),
      );
    }

    final state = ref.watch(inventoryListProvider(householdId));
    final notifier = ref.read(inventoryListProvider(householdId).notifier);
    final locationsAsync = ref.watch(storageLocationsProvider(householdId));
    final textTheme = Theme.of(context).textTheme;

    return FreshlyAtmosphericScaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Inventory'),
            if (household != null)
              Text(
                household.name,
                style: textTheme.bodySmall,
              ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            tooltip: 'Sort inventory',
            onSelected: (value) {
              final parts = value.split(':');
              notifier.updateFilter(
                state.filter.copyWith(sort: parts[0], order: parts[1]),
              );
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'created_at:desc',
                child: Text('Recently Added'),
              ),
              PopupMenuItem(
                value: 'priority:asc',
                child: Text('Priority (Urgent First)'),
              ),
              PopupMenuItem(
                value: 'name:asc',
                child: Text('Name (A-Z)'),
              ),
              PopupMenuItem(
                value: 'quantity:asc',
                child: Text('Quantity (Low to High)'),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.document_scanner_outlined),
            tooltip: 'Scan food package',
            onPressed: () => context.go('/scan'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/inventory/new'),
        backgroundColor: FreshlyColors.primary,
        foregroundColor: FreshlyColors.textOnPrimary,
        shape: const StadiumBorder(),
        icon: const Icon(Icons.add),
        label: const Text('Add Item'),
      ),
      body: RefreshIndicator(
        onRefresh: notifier.load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            FreshlySpacing.s4,
            FreshlySpacing.s2,
            FreshlySpacing.s4,
            FreshlySpacing.s16,
          ),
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
            const FreshlyEyebrow(
              'Search & Filter',
              color: FreshlyColors.primary,
            ),
            const SizedBox(height: FreshlySpacing.s2),
            TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search food items...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          notifier.updateFilter(
                            state.filter.copyWith(search: ''),
                          );
                        },
                      )
                    : null,
              ),
              onChanged: (value) {
                setState(() {});
                notifier.updateFilter(state.filter.copyWith(search: value));
              },
            ),
            const SizedBox(height: FreshlySpacing.s3),
            // Status filter row
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChipOption(
                    label: 'Active',
                    selected: state.filter.status == InventoryStatus.active,
                    onTap: () => notifier.updateFilter(
                      state.filter.copyWith(status: InventoryStatus.active),
                    ),
                  ),
                  const SizedBox(width: FreshlySpacing.s2),
                  _FilterChipOption(
                    label: 'Depleted',
                    selected: state.filter.status == InventoryStatus.depleted,
                    onTap: () => notifier.updateFilter(
                      state.filter.copyWith(status: InventoryStatus.depleted),
                    ),
                  ),
                  const SizedBox(width: FreshlySpacing.s2),
                  _FilterChipOption(
                    label: 'Archived',
                    selected: state.filter.status == InventoryStatus.archived,
                    onTap: () => notifier.updateFilter(
                      state.filter.copyWith(status: InventoryStatus.archived),
                    ),
                  ),
                  const SizedBox(width: FreshlySpacing.s2),
                  _FilterChipOption(
                    label: 'All Statuses',
                    selected: state.filter.status == null,
                    onTap: () => notifier.updateFilter(
                      state.filter.copyWith(clearStatus: true),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: FreshlySpacing.s2),
            // Expiry priority filter row
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChipOption(
                    label: 'All Priorities',
                    selected: state.filter.priority == null,
                    onTap: () => notifier.updateFilter(
                      state.filter.copyWith(clearPriority: true),
                    ),
                  ),
                  const SizedBox(width: FreshlySpacing.s2),
                  ...ExpiryPriority.values.map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(right: FreshlySpacing.s2),
                      child: _FilterChipOption(
                        label: p.label,
                        selected: state.filter.priority == p,
                        onTap: () => notifier.updateFilter(
                          state.filter.copyWith(priority: p),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Storage location filter row
            locationsAsync.when(
              data: (locations) {
                if (locations.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: FreshlySpacing.s2),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FilterChipOption(
                          label: 'All Locations',
                          selected: state.filter.storageLocationId == null,
                          onTap: () => notifier.updateFilter(
                            state.filter.copyWith(clearStorageLocation: true),
                          ),
                        ),
                        const SizedBox(width: FreshlySpacing.s2),
                        ...locations.map(
                          (loc) => Padding(
                            padding:
                                const EdgeInsets.only(right: FreshlySpacing.s2),
                            child: _FilterChipOption(
                              label: loc.name,
                              selected: state.filter.storageLocationId == loc.id,
                              onTap: () => notifier.updateFilter(
                                state.filter.copyWith(storageLocationId: loc.id),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: FreshlySpacing.s4),
            if (state.isLoading && state.items.isEmpty)
              const Padding(
                padding: EdgeInsets.all(FreshlySpacing.s8),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state.errorMessage != null && state.items.isEmpty)
              FreshlyCard(
                variant: FreshlyCardVariant.glass,
                borderRadius: FreshlyRadii.heroRadius,
                child: FreshlyErrorState(
                  message: state.errorMessage!,
                  onRetry: notifier.load,
                ),
              )
            else if (state.items.isEmpty)
              FreshlyCard(
                variant: FreshlyCardVariant.glass,
                borderRadius: FreshlyRadii.heroRadius,
                child: state.filter.hasActiveFilters
                    ? FreshlyEmptyState(
                        icon: Icons.filter_alt_off_outlined,
                        title: 'No matching items',
                        message:
                            'Try clearing search or filter selections to see your household inventory.',
                        primaryLabel: 'Clear Filters',
                        onPrimary: () {
                          _searchController.clear();
                          notifier.resetFilters();
                        },
                      )
                    : FreshlyEmptyState(
                        icon: Icons.kitchen_outlined,
                        title: 'No inventory items yet',
                        message:
                            'Add food manually or scan a package label to start tracking freshness.',
                        primaryLabel: 'Add Item Manually',
                        onPrimary: () => context.push('/inventory/new'),
                        secondaryLabel: 'Scan Food Package',
                        onSecondary: () => context.go('/scan'),
                      ),
              )
            else ...[
              FreshlyEyebrow(
                'Tracked Batches (${state.items.length})',
                color: FreshlyColors.primary,
              ),
              const SizedBox(height: FreshlySpacing.s2),
              ...state.items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: FreshlySpacing.s3),
                  child: _InventoryItemCard(
                    item: item,
                    onTap: () => context.push('/inventory/${item.id}'),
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

class _FilterChipOption extends StatelessWidget {
  const _FilterChipOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

class _InventoryItemCard extends StatelessWidget {
  const _InventoryItemCard({
    required this.item,
    required this.onTap,
  });

  final InventoryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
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
                      '${item.storageLocationName != null ? ' • ${item.storageLocationName}' : ''}'
                      '${item.categoryName != null ? ' • ${item.categoryName}' : ''}',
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
          if (item.packageDate != null ||
              item.estimatedShelfLifeEnd != null ||
              item.isLocalOnly) ...[
            const SizedBox(height: FreshlySpacing.s3),
            Wrap(
              spacing: FreshlySpacing.s3,
              runSpacing: FreshlySpacing.s1,
              children: [
                if (item.packageDate != null)
                  Text(
                    '${item.packageDateType.label}: ${FreshlyFormatters.formatDateString(item.packageDate)}',
                    style: FreshlyTypography.mono(fontSize: 12),
                  ),
                if (item.estimatedShelfLifeEnd != null)
                  Text(
                    'Est. Shelf-Life: ${FreshlyFormatters.formatDateString(item.estimatedShelfLifeEnd)}',
                    style: FreshlyTypography.mono(fontSize: 12),
                  ),
                if (item.isLocalOnly)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: FreshlySpacing.s2,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: FreshlyColors.warningSurface,
                      borderRadius: FreshlyRadii.pillRadius,
                      border: Border.all(color: FreshlyColors.warningBorder),
                    ),
                    child: const Text(
                      'Queued Offline',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: FreshlyColors.warningText,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
