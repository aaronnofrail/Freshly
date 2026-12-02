import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/enums.dart';
import '../../core/models/household_models.dart';
import '../../core/models/inventory_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers/core_providers.dart';
import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import '../auth/auth_provider.dart';
import '../households/household_provider.dart';
import 'inventory_provider.dart';

/// Manual inventory creation & editing form (works independently of AI/camera and queues offline).
class InventoryFormScreen extends ConsumerStatefulWidget {
  const InventoryFormScreen({super.key, this.itemId});

  final String? itemId;

  bool get isEditing => itemId != null;

  @override
  ConsumerState<InventoryFormScreen> createState() =>
      _InventoryFormScreenState();
}

class _InventoryFormScreenState extends ConsumerState<InventoryFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _notesController = TextEditingController();

  String? _categoryId;
  String _unit = 'piece';
  String? _storageLocationId;
  StorageCondition _storageCondition = StorageCondition.unknown;
  String? _purchaseDate;
  String? _packageDate;
  PackageDateType _packageDateType = PackageDateType.unknown;
  DateTime? _openedAt;

  InventoryItem? _existingItem;
  bool _loadingExisting = false;
  bool _submitting = false;
  bool _dirty = false;
  String? _errorMessage;

  static const List<String> _fallbackUnits = [
    'piece',
    'g',
    'kg',
    'ml',
    'l',
    'pack',
    'bottle',
    'box',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.isEditing) {
      _loadExisting();
    }
  }

  Future<void> _loadExisting() async {
    setState(() => _loadingExisting = true);
    try {
      final res = await ref
          .read(inventoryRepositoryProvider)
          .getInventoryItem(widget.itemId!);
      final item = res.item;
      if (!mounted) return;
      setState(() {
        _existingItem = item;
        _nameController.text = item.name;
        _quantityController.text = item.quantity.toString();
        _notesController.text = item.notes ?? '';
        _categoryId = item.categoryId.isNotEmpty ? item.categoryId : null;
        _unit = item.unit;
        _storageLocationId = item.storageLocationId;
        _storageCondition = item.storageCondition;
        _purchaseDate = item.purchaseDate;
        _packageDate = item.packageDate;
        _packageDateType = item.packageDateType;
        _openedAt = item.openedAt;
        _loadingExisting = false;
        _dirty = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingExisting = false;
        _errorMessage = e.message;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({
    required String? initialIso,
    required ValueChanged<String?> onSelected,
  }) async {
    final initial =
        initialIso != null ? DateTime.tryParse(initialIso) : DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _dirty = true;
        onSelected(DateFormat('yyyy-MM-dd').format(picked));
      });
    }
  }

  Future<void> _submit(
    List<FoodCategory> categories,
    List<StorageLocation> locations,
  ) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final householdId = ref.read(householdProvider).activeHouseholdId;
    if (householdId == null || householdId.isEmpty) {
      setState(() => _errorMessage = 'Select an active household first.');
      return;
    }

    final selectedCategoryId = _categoryId ??
        (categories.isNotEmpty ? categories.first.id : null);
    if (selectedCategoryId == null) {
      setState(() {
        _errorMessage =
            'Food categories are not cached yet. Connect to the internet once to load categories.';
      });
      return;
    }

    String? categoryName;
    for (final c in categories) {
      if (c.id == selectedCategoryId) {
        categoryName = c.name;
        break;
      }
    }

    String? locationName;
    for (final l in locations) {
      if (l.id == _storageLocationId) {
        locationName = l.name;
        break;
      }
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final repo = ref.read(inventoryRepositoryProvider);
      final sync = ref.read(syncControllerProvider.notifier);
      final actorUserId = ref.read(authProvider).user?.id ?? '';

      if (widget.isEditing && _existingItem != null) {
        final res = await repo.updateInventoryItem(
          current: _existingItem!,
          name: _nameController.text.trim(),
          categoryId: selectedCategoryId,
          categoryName: categoryName,
          storageLocationId: _storageLocationId,
          storageLocationName: locationName,
          storageCondition: _storageCondition,
          purchaseDate: _purchaseDate,
          packageDate: _packageDate,
          packageDateType: _packageDateType,
          openedAt: _openedAt,
          notes: _notesController.text,
        );
        if (res.queuedOffline) {
          sync.markOffline();
        } else {
          sync.markOnline();
        }
        await sync.refreshQueueState();
        ref.invalidate(inventoryListProvider(householdId));
        ref.invalidate(inventoryDetailProvider(widget.itemId!));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.queuedOffline
                  ? 'Changes saved offline — queued for sync.'
                  : 'Inventory item updated.',
            ),
          ),
        );
        context.pop();
      } else {
        final quantity = double.parse(_quantityController.text.trim());
        final res = await repo.createInventoryItem(
          householdId: householdId,
          actorUserId: actorUserId,
          name: _nameController.text.trim(),
          categoryId: selectedCategoryId,
          categoryName: categoryName,
          quantity: quantity,
          unit: _unit,
          storageLocationId: _storageLocationId,
          storageLocationName: locationName,
          storageCondition: _storageCondition,
          purchaseDate: _purchaseDate,
          packageDate: _packageDate,
          packageDateType: _packageDateType,
          openedAt: _openedAt,
          notes: _notesController.text,
        );
        if (res.queuedOffline) {
          sync.markOffline();
        } else {
          sync.markOnline();
        }
        await sync.refreshQueueState();
        ref.invalidate(inventoryListProvider(householdId));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.queuedOffline
                  ? 'Item saved offline — queued for sync.'
                  : 'Item added to inventory.',
            ),
          ),
        );
        context.pushReplacement('/inventory/${res.item.id}');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = e.message;
      });
    }
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard unsaved changes?'),
        content: const Text('Your entered food details will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Editing'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final householdId = ref.watch(householdProvider).activeHouseholdId ?? '';
    final categoriesAsync = ref.watch(foodCategoriesProvider);
    final unitsAsync = ref.watch(measurementUnitsProvider);
    final locationsAsync = ref.watch(storageLocationsProvider(householdId));

    final categories = categoriesAsync.valueOrNull ?? const <FoodCategory>[];
    final units = unitsAsync.valueOrNull ?? const <MeasurementUnit>[];
    final locations = locationsAsync.valueOrNull ?? const <StorageLocation>[];

    final unitCodes = units.isNotEmpty
        ? units.map((u) => u.code).toList()
        : _fallbackUnits;
    if (!unitCodes.contains(_unit)) {
      unitCodes.insert(0, _unit);
    }

    if (_categoryId == null && categories.isNotEmpty) {
      _categoryId = categories.first.id;
    }

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _confirmDiscard();
        if (shouldPop && context.mounted) {
          context.pop();
        }
      },
      child: FreshlyAtmosphericScaffold(
        appBar: AppBar(
          title: Text(widget.isEditing ? 'Edit Item' : 'Add Food Manually'),
          actions: [
            if (!widget.isEditing)
              Padding(
                padding: const EdgeInsets.only(right: FreshlySpacing.s3),
                child: FreshlyPillButton(
                  label: 'Scan',
                  icon: Icons.document_scanner_outlined,
                  variant: FreshlyButtonVariant.secondary,
                  compact: true,
                  onPressed: () => context.go('/scan'),
                ),
              ),
          ],
        ),
        body: _loadingExisting
            ? const Center(child: CircularProgressIndicator())
            : Form(
                key: _formKey,
                onChanged: () => _dirty = true,
                child: ListView(
                  padding: const EdgeInsets.all(FreshlySpacing.s4),
                  children: [
                    FreshlyCard(
                      variant: FreshlyCardVariant.solid,
                      borderRadius: FreshlyRadii.heroRadius,
                      padding: const EdgeInsets.all(FreshlySpacing.s5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FreshlyEyebrow(
                            widget.isEditing ? 'Edit Batch' : 'Manual Entry',
                            color: FreshlyColors.primary,
                          ),
                          const SizedBox(height: FreshlySpacing.s3),
                          if (_errorMessage != null) ...[
                            FreshlyCard(
                              backgroundColor: FreshlyColors.errorSurface,
                              borderColor: FreshlyColors.errorBorder,
                              boxShadow: const [],
                              child: Text(
                                _errorMessage!,
                                style:
                                    const TextStyle(color: FreshlyColors.error),
                              ),
                            ),
                            const SizedBox(height: FreshlySpacing.s4),
                          ],
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              labelText: 'Food Name *',
                              hintText: 'e.g. Organic Whole Milk',
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'Food name is required.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: FreshlySpacing.s4),
                          if (!widget.isEditing) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: TextFormField(
                                    controller: _quantityController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Quantity *',
                                    ),
                                    validator: (v) {
                                      final parsed =
                                          double.tryParse(v?.trim() ?? '');
                                      if (parsed == null || parsed <= 0) {
                                        return 'Must be > 0';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: FreshlySpacing.s3),
                                Expanded(
                                  flex: 3,
                                  child: DropdownButtonFormField<String>(
                                    initialValue: _unit,
                                    decoration: const InputDecoration(
                                      labelText: 'Unit *',
                                    ),
                                    items: unitCodes
                                        .map(
                                          (code) => DropdownMenuItem(
                                            value: code,
                                            child: Text(code),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (v) {
                                      if (v != null) {
                                        setState(() {
                                          _unit = v;
                                          _dirty = true;
                                        });
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: FreshlySpacing.s4),
                          ],
                          DropdownButtonFormField<String>(
                            initialValue:
                                categories.any((c) => c.id == _categoryId)
                                ? _categoryId
                                : null,
                            decoration: InputDecoration(
                              labelText: 'Category *',
                              suffixIcon: categoriesAsync.hasError
                                  ? IconButton(
                                      icon: const Icon(Icons.refresh),
                                      tooltip: 'Reload categories',
                                      onPressed: () => ref
                                          .invalidate(foodCategoriesProvider),
                                    )
                                  : null,
                            ),
                            items: categories
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c.id,
                                    child: Text(c.name),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              setState(() {
                                _categoryId = v;
                                _dirty = true;
                              });
                            },
                            validator: (v) {
                              if (v == null || v.isEmpty) {
                                return 'Select a food category.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: FreshlySpacing.s4),
                          DropdownButtonFormField<String?>(
                            initialValue: locations
                                    .any((l) => l.id == _storageLocationId)
                                ? _storageLocationId
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Storage Location (optional)',
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Unassigned'),
                              ),
                              ...locations.map(
                                (l) => DropdownMenuItem<String?>(
                                  value: l.id,
                                  child: Text(l.name),
                                ),
                              ),
                            ],
                            onChanged: (v) {
                              setState(() {
                                _storageLocationId = v;
                                _dirty = true;
                              });
                            },
                          ),
                          const SizedBox(height: FreshlySpacing.s4),
                          DropdownButtonFormField<StorageCondition>(
                            initialValue: _storageCondition,
                            decoration: const InputDecoration(
                              labelText: 'Storage Condition',
                            ),
                            items: StorageCondition.values
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(c.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() {
                                  _storageCondition = v;
                                  _dirty = true;
                                });
                              }
                            },
                          ),
                          const SizedBox(height: FreshlySpacing.s4),
                          _DatePickerField(
                            label: 'Package Date (optional)',
                            value: _packageDate,
                            onPick: () => _pickDate(
                              initialIso: _packageDate,
                              onSelected: (v) => _packageDate = v,
                            ),
                            onClear: _packageDate == null
                                ? null
                                : () => setState(() {
                                      _packageDate = null;
                                      _dirty = true;
                                    }),
                          ),
                          const SizedBox(height: FreshlySpacing.s4),
                          DropdownButtonFormField<PackageDateType>(
                            initialValue: _packageDateType,
                            decoration: const InputDecoration(
                              labelText: 'Package Date Type',
                            ),
                            items: PackageDateType.values
                                .map(
                                  (t) => DropdownMenuItem(
                                    value: t,
                                    child: Text(t.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() {
                                  _packageDateType = v;
                                  _dirty = true;
                                });
                              }
                            },
                          ),
                          const SizedBox(height: FreshlySpacing.s4),
                          _DatePickerField(
                            label: 'Purchase Date (optional)',
                            value: _purchaseDate,
                            onPick: () => _pickDate(
                              initialIso: _purchaseDate,
                              onSelected: (v) => _purchaseDate = v,
                            ),
                            onClear: _purchaseDate == null
                                ? null
                                : () => setState(() {
                                      _purchaseDate = null;
                                      _dirty = true;
                                    }),
                          ),
                          const SizedBox(height: FreshlySpacing.s4),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Item has been opened'),
                            subtitle: Text(
                              _openedAt != null
                                  ? 'Opened: ${DateFormat('yyyy-MM-dd').format(_openedAt!)}'
                                  : 'Not opened yet',
                            ),
                            value: _openedAt != null,
                            onChanged: (val) {
                              setState(() {
                                _openedAt = val ? DateTime.now().toUtc() : null;
                                _dirty = true;
                              });
                            },
                          ),
                          const SizedBox(height: FreshlySpacing.s3),
                          TextFormField(
                            controller: _notesController,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Notes (optional)',
                              hintText: 'Brand, preparation notes, etc.',
                            ),
                          ),
                          const SizedBox(height: FreshlySpacing.s6),
                          FreshlyPillButton(
                            label: widget.isEditing
                                ? 'Save Changes'
                                : 'Save to Inventory',
                            variant: FreshlyButtonVariant.primary,
                            trailingArrow: true,
                            expanded: true,
                            isLoading: _submitting,
                            onPressed: _submitting
                                ? null
                                : () => _submit(categories, locations),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _DatePickerField extends StatelessWidget {
  const _DatePickerField({
    required this.label,
    required this.value,
    required this.onPick,
    this.onClear,
  });

  final String label;
  final String? value;
  final VoidCallback onPick;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPick,
      borderRadius: FreshlyRadii.controlRadius,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: onClear != null
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  tooltip: 'Clear date',
                  onPressed: onClear,
                )
              : const Icon(Icons.calendar_today_outlined),
        ),
        child: Text(
          value ?? 'Select date',
          style: TextStyle(
            color: value != null
                ? FreshlyColors.textPrimary
                : FreshlyColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
