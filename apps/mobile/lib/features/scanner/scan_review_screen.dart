import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/enums.dart';
import '../../core/models/feature_models.dart';
import '../../core/models/household_models.dart';
import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import '../households/household_provider.dart';
import 'scan_provider.dart';

/// Mandatory human-in-the-loop review & confirmation screen for AI scan output.
class ScanReviewScreen extends ConsumerStatefulWidget {
  const ScanReviewScreen({super.key});

  @override
  ConsumerState<ScanReviewScreen> createState() => _ScanReviewScreenState();
}

class _ScanReviewScreenState extends ConsumerState<ScanReviewScreen> {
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
  String? _seededCandidateId;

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
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _applyCandidate(ScanCandidate candidate) {
    if (_seededCandidateId == candidate.id) return;
    _seededCandidateId = candidate.id;
    _nameController.text = candidate.suggestedName;
    if (candidate.suggestedQuantity != null &&
        candidate.suggestedQuantity! > 0) {
      _quantityController.text = candidate.suggestedQuantity.toString();
    } else {
      _quantityController.text = '1';
    }
    if (candidate.suggestedUnit != null &&
        candidate.suggestedUnit!.trim().isNotEmpty) {
      _unit = candidate.suggestedUnit!.trim();
    }
    if (candidate.suggestedCategoryId != null &&
        candidate.suggestedCategoryId!.isNotEmpty) {
      _categoryId = candidate.suggestedCategoryId;
    }
    _packageDate = candidate.suggestedPackageDate;
    _packageDateType =
        candidate.suggestedPackageDateType ?? PackageDateType.unknown;
    if (candidate.suggestedBrand != null &&
        candidate.suggestedBrand!.trim().isNotEmpty) {
      _notesController.text = 'Brand: ${candidate.suggestedBrand!.trim()}';
    }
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
        onSelected(DateFormat('yyyy-MM-dd').format(picked));
      });
    }
  }

  Future<void> _confirmSave(
    List<FoodCategory> categories,
    ScanCandidate candidate,
  ) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final householdId = ref.read(householdProvider).activeHouseholdId;
    if (householdId == null || householdId.isEmpty) return;

    final selectedCategoryId =
        _categoryId ?? (categories.isNotEmpty ? categories.first.id : null);
    if (selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a food category before confirming.'),
        ),
      );
      return;
    }

    final quantity = double.parse(_quantityController.text.trim());
    final res = await ref.read(scanFlowProvider.notifier).confirmCandidate(
          householdId: householdId,
          candidateId: candidate.id,
          name: _nameController.text.trim(),
          categoryId: selectedCategoryId,
          quantity: quantity,
          unit: _unit,
          storageLocationId: _storageLocationId,
          storageCondition: _storageCondition,
          purchaseDate: _purchaseDate,
          packageDate: _packageDate,
          packageDateType: _packageDateType,
          notes: _notesController.text,
        );

    if (res != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Confirmed and added "${res.inventoryItem.name}".'),
        ),
      );
      context.go('/inventory/${res.inventoryItem.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scanState = ref.watch(scanFlowProvider);
    final candidate = scanState.selectedCandidate;
    final householdId = ref.watch(householdProvider).activeHouseholdId ?? '';
    final categories =
        ref.watch(foodCategoriesProvider).valueOrNull ?? const <FoodCategory>[];
    final units = ref.watch(measurementUnitsProvider).valueOrNull ??
        const <MeasurementUnit>[];
    final locations =
        ref.watch(storageLocationsProvider(householdId)).valueOrNull ??
            const <StorageLocation>[];
    final textTheme = Theme.of(context).textTheme;

    if (candidate != null) {
      _applyCandidate(candidate);
    }
    if (_categoryId == null && categories.isNotEmpty) {
      _categoryId = categories.first.id;
    }

    final unitCodes =
        units.isNotEmpty ? units.map((u) => u.code).toList() : [..._fallbackUnits];
    if (!unitCodes.contains(_unit)) {
      unitCodes.insert(0, _unit);
    }

    if (scanState.session == null || candidate == null) {
      return FreshlyAtmosphericScaffold(
        appBar: AppBar(title: const Text('Review Scan Result')),
        body: FreshlyEmptyState(
          icon: Icons.document_scanner_outlined,
          title: 'No usable scan candidates',
          message:
              'We could not extract a confirmed food candidate from that image. Retake the photo or enter the item manually.',
          primaryLabel: 'Switch to Manual Entry',
          onPrimary: () => context.pushReplacement('/inventory/new'),
          secondaryLabel: 'Retry Scan',
          onSecondary: () {
            ref.read(scanFlowProvider.notifier).reset();
            context.go('/scan');
          },
        ),
      );
    }

    final confidencePct = (candidate.confidence * 100).clamp(0, 100).round();
    final hasUncertainty = candidate.confidence < 0.75 ||
        candidate.uncertainFields.isNotEmpty ||
        candidate.requiresReview;
    final confidenceDots =
        confidencePct == 0 ? 0 : (confidencePct / 20).ceil().clamp(1, 5);

    return FreshlyAtmosphericScaffold(
      appBar: AppBar(
        title: const Text('Review & Confirm Scan'),
        actions: [
          TextButton(
            onPressed: scanState.isBusy
                ? null
                : () async {
                    await ref.read(scanFlowProvider.notifier).rejectOrCancel();
                    if (context.mounted) context.go('/scan');
                  },
            child: const Text('Reject'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(FreshlySpacing.s4),
          children: [
            const FreshlyDisclaimerNote(
              text:
                  'Candidate extraction requires your confirmation before creating an inventory item. Extraction confidence is not a food safety verdict.',
            ),
            const SizedBox(height: FreshlySpacing.s4),

            if (scanState.errorMessage != null) ...[
              FreshlyCard(
                backgroundColor: FreshlyColors.errorSurface,
                borderColor: FreshlyColors.errorBorder,
                child: Text(
                  scanState.errorMessage!,
                  style: textTheme.bodyMedium?.copyWith(
                    color: FreshlyColors.error,
                  ),
                ),
              ),
              const SizedBox(height: FreshlySpacing.s4),
            ],

            // Image preview if local file exists
            if (scanState.imagePath != null &&
                File(scanState.imagePath!).existsSync()) ...[
              ClipRRect(
                borderRadius: FreshlyRadii.cardRadius,
                child: Image.file(
                  File(scanState.imagePath!),
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: FreshlySpacing.s4),
            ],

            // Candidate confidence & uncertainty disclosure
            FreshlyCard(
              backgroundColor: hasUncertainty
                  ? FreshlyColors.warningSurface
                  : FreshlyColors.infoSurface,
              borderColor: hasUncertainty
                  ? FreshlyColors.warningBorder
                  : FreshlyColors.infoBorder,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FreshlyEyebrow(
                    'AI Candidate Extraction',
                    color: hasUncertainty
                        ? FreshlyColors.warningText
                        : FreshlyColors.info,
                  ),
                  const SizedBox(height: FreshlySpacing.s2),
                  Row(
                    children: [
                      Icon(
                        hasUncertainty
                            ? Icons.warning_amber_rounded
                            : Icons.auto_awesome_outlined,
                        color: hasUncertainty
                            ? FreshlyColors.warningText
                            : FreshlyColors.info,
                      ),
                      const SizedBox(width: FreshlySpacing.s2),
                      Expanded(
                        child: Text(
                          'Unconfirmed AI Candidate • $confidencePct% Confidence',
                          style: textTheme.titleSmall?.copyWith(
                            color: hasUncertainty
                                ? FreshlyColors.warningText
                                : FreshlyColors.info,
                          ),
                        ),
                      ),
                      FreshlyDotMeter(
                        total: 5,
                        active: confidenceDots,
                        activeColor: hasUncertainty
                            ? FreshlyColors.warningText
                            : FreshlyColors.info,
                        dotSize: 8,
                        spacing: 4,
                        semanticLabel: '$confidencePct% confidence',
                      ),
                    ],
                  ),
                  const SizedBox(height: FreshlySpacing.s2),
                  Text(
                    candidate.confidence < 0.75
                        ? 'Low confidence extraction — carefully verify the food name, quantity, and any package date below.'
                        : 'Review and correct the extracted candidate values below before saving.',
                    style: textTheme.bodySmall?.copyWith(
                      color: FreshlyColors.textPrimary,
                    ),
                  ),
                  if (candidate.uncertainFields.isNotEmpty) ...[
                    const SizedBox(height: FreshlySpacing.s2),
                    Text(
                      'Uncertain fields:',
                      style: textTheme.labelMedium,
                    ),
                    const SizedBox(height: FreshlySpacing.s1),
                    Wrap(
                      spacing: FreshlySpacing.s2,
                      runSpacing: FreshlySpacing.s1,
                      children: candidate.uncertainFields
                          .map(
                            (field) => Chip(
                              label: Text(field),
                              visualDensity: VisualDensity.compact,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  if (candidate.extractedText != null &&
                      candidate.extractedText!.trim().isNotEmpty) ...[
                    const SizedBox(height: FreshlySpacing.s2),
                    Text('Extracted OCR Text:', style: textTheme.labelMedium),
                    const SizedBox(height: 2),
                    Text(
                      candidate.extractedText!,
                      style: FreshlyTypography.mono(fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),

            if (scanState.candidates.length > 1) ...[
              const SizedBox(height: FreshlySpacing.s3),
              Text('Candidate Matches', style: textTheme.titleSmall),
              const SizedBox(height: FreshlySpacing.s2),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < scanState.candidates.length; i++)
                      Padding(
                        padding:
                            const EdgeInsets.only(right: FreshlySpacing.s2),
                        child: ChoiceChip(
                          label: Text(
                            scanState.candidates[i].suggestedName.isNotEmpty
                                ? scanState.candidates[i].suggestedName
                                : 'Candidate ${i + 1}',
                          ),
                          selected: i == scanState.selectedCandidateIndex,
                          onSelected: (_) {
                            setState(() {
                              _seededCandidateId = null;
                              ref
                                  .read(scanFlowProvider.notifier)
                                  .selectCandidate(i);
                            });
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: FreshlySpacing.s5),
            FreshlyCard(
              variant: FreshlyCardVariant.solid,
              borderRadius: FreshlyRadii.heroRadius,
              padding: const EdgeInsets.all(FreshlySpacing.s5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FreshlyEyebrow(
                    'Human Confirmation',
                    color: FreshlyColors.primary,
                  ),
                  const SizedBox(height: FreshlySpacing.s1),
                  const FreshlySectionHeader(
                    title: 'Confirm Inventory Details',
                    subtitle: 'Edit any extracted field before saving',
                  ),
                  const SizedBox(height: FreshlySpacing.s4),
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(labelText: 'Food Name *'),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Food name is required.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: FreshlySpacing.s4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _quantityController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration:
                              const InputDecoration(labelText: 'Quantity *'),
                          validator: (v) {
                            final parsed = double.tryParse(v?.trim() ?? '');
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
                          decoration:
                              const InputDecoration(labelText: 'Unit *'),
                          items: unitCodes
                              .map(
                                (code) => DropdownMenuItem(
                                  value: code,
                                  child: Text(code),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _unit = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: FreshlySpacing.s4),
                  DropdownButtonFormField<String>(
                    initialValue:
                        categories.any((c) => c.id == _categoryId)
                        ? _categoryId
                        : null,
                    decoration: const InputDecoration(labelText: 'Category *'),
                    items: categories
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _categoryId = v),
                    validator: (v) {
                      if (v == null || v.isEmpty) {
                        return 'Select a food category.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: FreshlySpacing.s4),
                  DropdownButtonFormField<String?>(
                    initialValue:
                        locations.any((l) => l.id == _storageLocationId)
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
                    onChanged: (v) => setState(() => _storageLocationId = v),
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
                      if (v != null) setState(() => _storageCondition = v);
                    },
                  ),
                  const SizedBox(height: FreshlySpacing.s4),
                  InkWell(
                    onTap: () => _pickDate(
                      initialIso: _packageDate,
                      onSelected: (v) => _packageDate = v,
                    ),
                    borderRadius: FreshlyRadii.controlRadius,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Candidate Package Date (optional)',
                        suffixIcon: _packageDate != null
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                tooltip: 'Clear package date',
                                onPressed: () =>
                                    setState(() => _packageDate = null),
                              )
                            : const Icon(Icons.calendar_today_outlined),
                      ),
                      child: Text(
                        _packageDate ?? 'Not detected / select date',
                        style: TextStyle(
                          color: _packageDate != null
                              ? FreshlyColors.textPrimary
                              : FreshlyColors.textSecondary,
                        ),
                      ),
                    ),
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
                      if (v != null) setState(() => _packageDateType = v);
                    },
                  ),
                  const SizedBox(height: FreshlySpacing.s4),
                  TextFormField(
                    controller: _notesController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                    ),
                  ),
                  const SizedBox(height: FreshlySpacing.s6),
                  FreshlyPillButton(
                    label: 'Confirm & Add to Inventory',
                    icon: Icons.check_circle_outline,
                    variant: FreshlyButtonVariant.primary,
                    trailingArrow: true,
                    expanded: true,
                    isLoading: scanState.isBusy,
                    onPressed: scanState.isBusy
                        ? null
                        : () => _confirmSave(categories, candidate),
                  ),
                  const SizedBox(height: FreshlySpacing.s3),
                  Row(
                    children: [
                      Expanded(
                        child: FreshlyPillButton(
                          label: 'Retake Scan',
                          variant: FreshlyButtonVariant.secondary,
                          expanded: true,
                          onPressed: scanState.isBusy
                              ? null
                              : () async {
                                  await ref
                                      .read(scanFlowProvider.notifier)
                                      .rejectOrCancel();
                                  if (context.mounted) context.go('/scan');
                                },
                        ),
                      ),
                      const SizedBox(width: FreshlySpacing.s3),
                      Expanded(
                        child: FreshlyPillButton(
                          label: 'Manual Entry',
                          variant: FreshlyButtonVariant.secondary,
                          expanded: true,
                          onPressed: scanState.isBusy
                              ? null
                              : () => context.push('/inventory/new'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
