import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/enums.dart';
import '../../core/models/inventory_models.dart';
import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import 'inventory_provider.dart';

/// Inventory item detail with explicit date-basis clarity (`Rule` / `Package Date` / `UNKNOWN`)
/// and offline-capable consumption, waste, and stock adjustment actions.
class InventoryDetailScreen extends ConsumerWidget {
  const InventoryDetailScreen({super.key, required this.itemId});

  final String itemId;

  Future<void> _showConsumeSheet(
    BuildContext context,
    WidgetRef ref,
    InventoryItem item,
  ) async {
    final qtyCtrl = TextEditingController(
      text: item.quantity >= 1 ? '1' : item.quantity.toString(),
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
                'Record Consumption',
                style: Theme.of(sheetCtx).textTheme.titleLarge,
              ),
              const SizedBox(height: FreshlySpacing.s1),
              Text(
                'Available: ${FreshlyFormatters.formatQuantity(item.quantity, item.unit)}',
                style: Theme.of(sheetCtx).textTheme.bodySmall,
              ),
              const SizedBox(height: FreshlySpacing.s4),
              TextFormField(
                controller: qtyCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Quantity Consumed (${item.unit})',
                ),
                validator: (v) {
                  final parsed = double.tryParse(v?.trim() ?? '');
                  if (parsed == null || parsed <= 0) {
                    return 'Enter a quantity greater than 0.';
                  }
                  if (parsed > item.quantity) {
                    return 'Cannot exceed available quantity (${item.quantity}).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: FreshlySpacing.s3),
              TextFormField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  hintText: 'e.g. Used in breakfast smoothie',
                ),
              ),
              const SizedBox(height: FreshlySpacing.s4),
              ElevatedButton(
                onPressed: () {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.of(sheetCtx).pop(true);
                  }
                },
                child: const Text('Confirm Consumption'),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true) {
      final qty = double.parse(qtyCtrl.text.trim());
      final res = await ref
          .read(inventoryDetailProvider(itemId).notifier)
          .recordConsumption(quantity: qty, notes: notesCtrl.text);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.ok
                  ? (res.queuedOffline
                      ? 'Consumption saved offline — queued for sync.'
                      : 'Consumption recorded.')
                  : (res.error ?? 'Failed to record consumption.'),
            ),
          ),
        );
      }
    }
    qtyCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _showWasteSheet(
    BuildContext context,
    WidgetRef ref,
    InventoryItem item,
  ) async {
    final qtyCtrl = TextEditingController(
      text: item.quantity >= 1 ? '1' : item.quantity.toString(),
    );
    final notesCtrl = TextEditingController();
    var reason = WasteReason.expired;
    final formKey = GlobalKey<FormState>();

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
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
                  'Record Waste / Discard',
                  style: Theme.of(sheetCtx).textTheme.titleLarge,
                ),
                const SizedBox(height: FreshlySpacing.s1),
                Text(
                  'Available: ${FreshlyFormatters.formatQuantity(item.quantity, item.unit)}',
                  style: Theme.of(sheetCtx).textTheme.bodySmall,
                ),
                const SizedBox(height: FreshlySpacing.s4),
                TextFormField(
                  controller: qtyCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Quantity Discarded (${item.unit})',
                  ),
                  validator: (v) {
                    final parsed = double.tryParse(v?.trim() ?? '');
                    if (parsed == null || parsed <= 0) {
                      return 'Enter a quantity greater than 0.';
                    }
                    if (parsed > item.quantity) {
                      return 'Cannot exceed available quantity (${item.quantity}).';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: FreshlySpacing.s3),
                DropdownButtonFormField<WasteReason>(
                  initialValue: reason,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  items: WasteReason.values
                      .map(
                        (r) => DropdownMenuItem(value: r, child: Text(r.label)),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => reason = v);
                  },
                ),
                const SizedBox(height: FreshlySpacing.s3),
                TextFormField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                  ),
                ),
                const SizedBox(height: FreshlySpacing.s4),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: FreshlyColors.error,
                  ),
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.of(sheetCtx).pop(true);
                    }
                  },
                  child: const Text('Confirm Discard'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirmed == true) {
      final qty = double.parse(qtyCtrl.text.trim());
      final res =
          await ref.read(inventoryDetailProvider(itemId).notifier).recordWaste(
                quantity: qty,
                reason: reason,
                notes: notesCtrl.text,
              );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.ok
                  ? (res.queuedOffline
                      ? 'Discard saved offline — queued for sync.'
                      : 'Discard recorded.')
                  : (res.error ?? 'Failed to record discard.'),
            ),
          ),
        );
      }
    }
    qtyCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _showAdjustSheet(
    BuildContext context,
    WidgetRef ref,
    InventoryItem item,
  ) async {
    final deltaCtrl = TextEditingController(text: '1');
    final reasonCtrl = TextEditingController();
    var txType = TransactionType.restocked;
    final formKey = GlobalKey<FormState>();

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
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
                  'Adjust or Restock Quantity',
                  style: Theme.of(sheetCtx).textTheme.titleLarge,
                ),
                const SizedBox(height: FreshlySpacing.s3),
                SegmentedButton<TransactionType>(
                  segments: const [
                    ButtonSegment(
                      value: TransactionType.restocked,
                      label: Text('Restock (+)'),
                    ),
                    ButtonSegment(
                      value: TransactionType.adjusted,
                      label: Text('Adjust (+/-)'),
                    ),
                  ],
                  selected: {txType},
                  onSelectionChanged: (sel) {
                    setState(() => txType = sel.first);
                  },
                ),
                const SizedBox(height: FreshlySpacing.s3),
                TextFormField(
                  controller: deltaCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText: txType == TransactionType.restocked
                        ? 'Amount Added (${item.unit})'
                        : 'Quantity Delta (e.g. -0.5 or 2) (${item.unit})',
                  ),
                  validator: (v) {
                    final parsed = double.tryParse(v?.trim() ?? '');
                    if (parsed == null || parsed == 0) {
                      return 'Enter a non-zero number.';
                    }
                    if (txType == TransactionType.restocked && parsed < 0) {
                      return 'Restock amount must be positive.';
                    }
                    if (item.quantity + parsed < 0) {
                      return 'Resulting quantity cannot be negative.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: FreshlySpacing.s3),
                TextFormField(
                  controller: reasonCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Reason / Note (optional)',
                  ),
                ),
                const SizedBox(height: FreshlySpacing.s4),
                ElevatedButton(
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.of(sheetCtx).pop(true);
                    }
                  },
                  child: const Text('Apply Quantity Change'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirmed == true) {
      final delta = double.parse(deltaCtrl.text.trim());
      final res =
          await ref.read(inventoryDetailProvider(itemId).notifier).adjustStock(
                transactionType: txType,
                quantityDelta: delta,
                reason: reasonCtrl.text,
              );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.ok
                  ? (res.queuedOffline
                      ? 'Adjustment saved offline — queued for sync.'
                      : 'Quantity updated.')
                  : (res.error ?? 'Failed to adjust quantity.'),
            ),
          ),
        );
      }
    }
    deltaCtrl.dispose();
    reasonCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(inventoryDetailProvider(itemId));
    final notifier = ref.read(inventoryDetailProvider(itemId).notifier);
    final item = state.item;
    final textTheme = Theme.of(context).textTheme;

    return FreshlyAtmosphericScaffold(
      appBar: AppBar(
        title: Text(item?.name ?? 'Item Detail'),
        actions: [
          if (item != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit item',
              onPressed: () => context.push('/inventory/${item.id}/edit'),
            ),
        ],
      ),
      body: state.isLoading && item == null
          ? const Center(child: CircularProgressIndicator())
          : state.errorMessage != null && item == null
              ? FreshlyErrorState(
                  message: state.errorMessage!,
                  onRetry: notifier.load,
                )
              : item == null
                  ? const FreshlyErrorState(message: 'Inventory item not found.')
                  : RefreshIndicator(
                      onRefresh: notifier.load,
                      child: ListView(
                        padding: const EdgeInsets.all(FreshlySpacing.s4),
                        children: [
                          if (state.fromCache)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: FreshlySpacing.s3,
                              ),
                              child: FreshlyCard(
                                backgroundColor: FreshlyColors.warningSurface,
                                borderColor: FreshlyColors.warningBorder,
                                child: Text(
                                  'Offline — showing cached item details. Stock changes will queue for sync.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: FreshlyColors.warningText,
                                  ),
                                ),
                              ),
                            ),
                          // Summary Card
                          FreshlyCard(
                            variant: FreshlyCardVariant.solid,
                            borderRadius: FreshlyRadii.heroRadius,
                            padding: const EdgeInsets.all(FreshlySpacing.s5),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const FreshlyEyebrow(
                                  'Batch Summary',
                                  color: FreshlyColors.primary,
                                ),
                                const SizedBox(height: FreshlySpacing.s2),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.name,
                                            style: textTheme.headlineSmall,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${item.categoryName ?? 'Category'} • ${item.status.label}',
                                            style: textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    FreshlyStatusBadge(
                                      statusCode: item.priority.apiValue,
                                    ),
                                  ],
                                ),
                                const Divider(),
                                FreshlyMetadataRow(
                                  label: 'Quantity',
                                  value: FreshlyFormatters.formatQuantity(
                                    item.quantity,
                                    item.unit,
                                  ),
                                ),
                                FreshlyMetadataRow(
                                  label: 'Storage Location',
                                  value: item.storageLocationName ?? 'Unassigned',
                                ),
                                FreshlyMetadataRow(
                                  label: 'Storage Condition',
                                  value: item.storageCondition.label,
                                ),
                                if (item.notes != null &&
                                    item.notes!.trim().isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: FreshlySpacing.s2,
                                    ),
                                    child: Text(
                                      'Notes: ${item.notes}',
                                      style: textTheme.bodySmall,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: FreshlySpacing.s4),

                          // Quick Stock Actions
                          if (item.status == InventoryStatus.active) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: FreshlyPillButton(
                                    label: 'Consume',
                                    icon: Icons.restaurant_outlined,
                                    variant: FreshlyButtonVariant.primary,
                                    expanded: true,
                                    onPressed: state.isMutating ||
                                            item.quantity <= 0
                                        ? null
                                        : () => _showConsumeSheet(
                                              context,
                                              ref,
                                              item,
                                            ),
                                  ),
                                ),
                                const SizedBox(width: FreshlySpacing.s2),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: FreshlyColors.error,
                                      side: const BorderSide(
                                        color: FreshlyColors.errorBorder,
                                      ),
                                    ),
                                    onPressed: state.isMutating ||
                                            item.quantity <= 0
                                        ? null
                                        : () => _showWasteSheet(
                                              context,
                                              ref,
                                              item,
                                            ),
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                    ),
                                    label: const Text('Discard'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: FreshlySpacing.s2),
                            FreshlyPillButton(
                              label: 'Adjust or Restock Quantity',
                              icon: Icons.tune,
                              variant: FreshlyButtonVariant.secondary,
                              expanded: true,
                              onPressed: state.isMutating
                                  ? null
                                  : () => _showAdjustSheet(context, ref, item),
                            ),
                          ] else if (item.status == InventoryStatus.archived)
                            FreshlyPillButton(
                              label: 'Restore Item',
                              icon: Icons.restore_from_trash,
                              variant: FreshlyButtonVariant.primary,
                              expanded: true,
                              onPressed: state.isMutating
                                  ? null
                                  : () async {
                                      final res = await notifier.restore();
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              res.ok
                                                  ? (res.queuedOffline
                                                      ? 'Restore queued offline.'
                                                      : 'Item restored.')
                                                  : (res.error ??
                                                      'Failed to restore item.'),
                                            ),
                                          ),
                                        );
                                      }
                                    },
                            ),

                          const SizedBox(height: FreshlySpacing.s5),
                          // Date & Expiry Intelligence Section
                          _ExpiryIntelligenceCard(
                            item: item,
                            latestEvaluation: item.latestEvaluation ??
                                (state.evaluations.isNotEmpty
                                    ? state.evaluations.first
                                    : null),
                            isMutating: state.isMutating,
                            onReEvaluate: () async {
                              final ok = await notifier.triggerEvaluation();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      ok
                                          ? 'Expiry evaluation updated.'
                                          : 'Could not re-evaluate right now.',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),

                          const SizedBox(height: FreshlySpacing.s5),
                          // Transaction History
                          const FreshlyEyebrow(
                            'Verified Ledger',
                            color: FreshlyColors.primary,
                          ),
                          const SizedBox(height: FreshlySpacing.s1),
                          FreshlySectionHeader(
                            title:
                                'Transaction History (${state.transactions.length})',
                          ),
                          const SizedBox(height: FreshlySpacing.s2),
                          if (state.transactions.isEmpty)
                            FreshlyCard(
                              variant: FreshlyCardVariant.glass,
                              child: Text(
                                'No transactions recorded yet.',
                                style: textTheme.bodySmall,
                              ),
                            )
                          else
                            ...state.transactions.map(
                              (tx) => Padding(
                                padding: const EdgeInsets.only(
                                  bottom: FreshlySpacing.s2,
                                ),
                                child: FreshlyCard(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              tx.transactionType.label,
                                              style: textTheme.titleSmall,
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              FreshlyFormatters.formatDateTime(
                                                tx.occurredAt,
                                              ),
                                              style: textTheme.bodySmall,
                                            ),
                                            if (tx.reason != null &&
                                                tx.reason!.isNotEmpty)
                                              Text(
                                                'Reason: ${tx.reason}',
                                                style: textTheme.bodySmall,
                                              ),
                                            if (tx.notes != null &&
                                                tx.notes!.isNotEmpty)
                                              Text(
                                                tx.notes!,
                                                style: textTheme.bodySmall,
                                              ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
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
                                            style: FreshlyTypography.mono(
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                          if (item.status != InventoryStatus.archived) ...[
                            const SizedBox(height: FreshlySpacing.s4),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: FreshlyColors.error,
                              ),
                              onPressed: state.isMutating
                                  ? null
                                  : () async {
                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Archive Item?'),
                                          content: Text(
                                            'Archive "${item.name}" from active inventory?',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.of(ctx).pop(false),
                                              child: const Text('Cancel'),
                                            ),
                                            ElevatedButton(
                                              onPressed: () =>
                                                  Navigator.of(ctx).pop(true),
                                              child: const Text('Archive'),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirm == true) {
                                        final res = await notifier.archive();
                                        if (context.mounted && res.ok) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                res.queuedOffline
                                                    ? 'Archive queued offline.'
                                                    : 'Item archived.',
                                              ),
                                            ),
                                          );
                                          context.pop();
                                        }
                                      }
                                    },
                              icon: const Icon(Icons.archive_outlined),
                              label: const Text('Archive Item'),
                            ),
                          ],
                        ],
                      ),
                    ),
    );
  }
}

class _ExpiryIntelligenceCard extends StatelessWidget {
  const _ExpiryIntelligenceCard({
    required this.item,
    required this.latestEvaluation,
    required this.isMutating,
    required this.onReEvaluate,
  });

  final InventoryItem item;
  final ExpiryEvaluation? latestEvaluation;
  final bool isMutating;
  final VoidCallback onReEvaluate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final basis = latestEvaluation?.dateBasis ?? DateBasis.none;
    final sourceLabel = FreshlyFormatters.dateBasisSourceLabel(basis);
    final isUnknownBasis =
        basis == DateBasis.none || item.priority == ExpiryPriority.unknown;

    return FreshlyCard(
      variant: FreshlyCardVariant.glass,
      borderRadius: FreshlyRadii.heroRadius,
      padding: const EdgeInsets.all(FreshlySpacing.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FreshlyEyebrow(
            'Expiry Intelligence',
            color: FreshlyColors.primary,
          ),
          const SizedBox(height: FreshlySpacing.s1),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Dates & Expiry Intelligence',
                  style: textTheme.titleMedium,
                ),
              ),
              FreshlyPillButton(
                label: 'Re-evaluate',
                icon: Icons.refresh,
                variant: FreshlyButtonVariant.secondary,
                compact: true,
                onPressed: isMutating ? null : onReEvaluate,
              ),
            ],
          ),
          const SizedBox(height: FreshlySpacing.s3),
          Container(
            padding: const EdgeInsets.all(FreshlySpacing.s4),
            decoration: BoxDecoration(
              color: FreshlyColors.surface,
              borderRadius: FreshlyRadii.insetRadius,
              border: Border.all(
                color: FreshlyColors.border,
                width: FreshlyElevation.borderWidth,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Separate Package Date vs Estimated Shelf-Life explicitly
                FreshlyMetadataRow(
                  label: 'Purchase Date',
                  value: FreshlyFormatters.formatDateString(item.purchaseDate),
                ),
                FreshlyMetadataRow(
                  label: 'Package Date',
                  value: FreshlyFormatters.formatDateString(item.packageDate),
                  badgeText:
                      item.packageDate != null ? item.packageDateType.label : null,
                ),
                FreshlyMetadataRow(
                  label: 'Opened At',
                  value: item.openedAt != null
                      ? FreshlyFormatters.formatDateTime(item.openedAt)
                      : 'Not opened',
                ),
                FreshlyMetadataRow(
                  label: 'Estimated Shelf-Life End',
                  value: FreshlyFormatters.formatDateString(
                    item.estimatedShelfLifeEnd,
                  ),
                  badgeText: item.estimatedShelfLifeEnd != null
                      ? 'Rule Estimate'
                      : null,
                ),
                const Divider(),
                Row(
                  children: [
                    Text('Signal Basis: ', style: textTheme.labelMedium),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: FreshlySpacing.s2,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isUnknownBasis
                            ? FreshlyColors.infoSurface
                            : FreshlyColors.primaryLight,
                        borderRadius: FreshlyRadii.pillRadius,
                        border: Border.all(
                          color: isUnknownBasis
                              ? FreshlyColors.infoBorder
                              : FreshlyColors.secondary,
                        ),
                      ),
                      child: Text(
                        sourceLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isUnknownBasis
                              ? FreshlyColors.info
                              : FreshlyColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                if (latestEvaluation?.evaluatedDate != null) ...[
                  const SizedBox(height: FreshlySpacing.s2),
                  FreshlyMetadataRow(
                    label: 'Evaluated Target Date',
                    value: FreshlyFormatters.formatDateString(
                      latestEvaluation!.evaluatedDate,
                    ),
                  ),
                ],
                if (latestEvaluation?.ruleReference != null) ...[
                  FreshlyMetadataRow(
                    label: 'Shelf-Life Rule',
                    value:
                        '${latestEvaluation!.ruleReference}${latestEvaluation!.ruleVersion != null ? ' (v${latestEvaluation!.ruleVersion})' : ''}',
                  ),
                ],
                const SizedBox(height: FreshlySpacing.s2),
                Text(
                  latestEvaluation?.explanation ??
                      (item.isLocalOnly
                          ? 'Created offline — expiry evaluation is UNKNOWN until synced with the server.'
                          : 'Insufficient date or category information to evaluate shelf life (UNKNOWN).'),
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          if (latestEvaluation != null &&
              latestEvaluation!.missingInformation.isNotEmpty) ...[
            const SizedBox(height: FreshlySpacing.s3),
            Text(
              'Missing information to refine estimate:',
              style: textTheme.labelMedium,
            ),
            const SizedBox(height: FreshlySpacing.s1),
            Wrap(
              spacing: FreshlySpacing.s2,
              runSpacing: FreshlySpacing.s1,
              children: latestEvaluation!.missingInformation
                  .map(
                    (info) => Chip(
                      label: Text(info),
                      visualDensity: VisualDensity.compact,
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: FreshlySpacing.s3),
          FreshlyDisclaimerNote(
            text: latestEvaluation?.disclaimer ??
                'Expiry priorities are consumption decision support signals, not a food safety certification.',
          ),
        ],
      ),
    );
  }
}
