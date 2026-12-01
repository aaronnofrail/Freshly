import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import '../households/household_provider.dart';
import 'scan_provider.dart';

/// Camera/gallery capture screen that uploads images for AI OCR & recognition
/// while keeping human review and manual entry fallback prominent.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key, this.imagePicker});

  final ImagePicker? imagePicker;

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  late final ImagePicker _picker;
  String? _pickerError;

  @override
  void initState() {
    super.initState();
    _picker = widget.imagePicker ?? ImagePicker();
  }

  Future<void> _pickAndScan(ImageSource source, String householdId) async {
    setState(() => _pickerError = null);
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 2048,
        imageQuality: 88,
      );
      if (picked == null || !mounted) return;

      final ready = await ref.read(scanFlowProvider.notifier).startScanFromFile(
            householdId: householdId,
            imageFile: File(picked.path),
          );
      if (ready && mounted) {
        context.push('/scan/review');
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _pickerError = e.code == 'camera_access_denied' ||
                e.code == 'photo_access_denied'
            ? 'Camera or photo permission was denied. You can grant permission in system settings or use Manual Entry below.'
            : (e.message ?? 'Camera or image library is unavailable.');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pickerError =
            'Could not capture or open image. Please try again or use Manual Entry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final householdState = ref.watch(householdProvider);
    final activeHousehold = householdState.activeHousehold;
    final householdId = activeHousehold?.id ?? '';
    final scanState = ref.watch(scanFlowProvider);
    final textTheme = Theme.of(context).textTheme;

    if (householdId.isEmpty) {
      return FreshlyAtmosphericScaffold(
        appBar: AppBar(title: const Text('Scan Food')),
        body: FreshlyEmptyState(
          icon: Icons.home_outlined,
          title: 'No active household',
          message: 'Select or create a household before scanning food items.',
          primaryLabel: 'Choose Household',
          onPrimary: () => context.go('/households'),
        ),
      );
    }

    return FreshlyAtmosphericScaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Scan Food Package'),
            if (activeHousehold != null)
              Text(activeHousehold.name, style: textTheme.bodySmall),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(FreshlySpacing.s4),
        children: [
          const FreshlyDisclaimerNote(
            text:
                'AI scan results are unconfirmed suggestions only. You must review and confirm details before adding to inventory. Freshly does not certify food safety.',
          ),
          const SizedBox(height: FreshlySpacing.s4),

          if (_pickerError != null) ...[
            FreshlyCard(
              backgroundColor: FreshlyColors.errorSurface,
              borderColor: FreshlyColors.errorBorder,
              child: Text(
                _pickerError!,
                style: textTheme.bodyMedium?.copyWith(
                  color: FreshlyColors.error,
                ),
              ),
            ),
            const SizedBox(height: FreshlySpacing.s4),
          ],

          if (scanState.errorMessage != null) ...[
            FreshlyCard(
              backgroundColor: FreshlyColors.errorSurface,
              borderColor: FreshlyColors.errorBorder,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    scanState.errorMessage!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: FreshlyColors.error,
                    ),
                  ),
                  if (scanState.session != null) ...[
                    const SizedBox(height: FreshlySpacing.s2),
                    TextButton(
                      onPressed: () async {
                        final ok = await ref
                            .read(scanFlowProvider.notifier)
                            .loadSession(scanState.session!.scanSessionId);
                        if (ok && context.mounted) {
                          context.push('/scan/review');
                        }
                      },
                      child: const Text('Retry Check'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: FreshlySpacing.s4),
          ],

          if (scanState.isBusy)
            FreshlyCard(
              variant: FreshlyCardVariant.solid,
              borderRadius: FreshlyRadii.heroRadius,
              padding: const EdgeInsets.all(FreshlySpacing.s6),
              child: Column(
                children: [
                  const FreshlyEyebrow(
                    'Processing Scan',
                    color: FreshlyColors.primary,
                  ),
                  const SizedBox(height: FreshlySpacing.s4),
                  const CircularProgressIndicator(),
                  const SizedBox(height: FreshlySpacing.s4),
                  Text(
                    scanState.statusMessage ?? 'Processing image...',
                    style: textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: FreshlySpacing.s2),
                  Text(
                    'Extracting candidate food name and package dates. Nothing is saved until you review and confirm.',
                    style: textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: FreshlySpacing.s4),
                  FreshlyPillButton(
                    label: 'Cancel Scan',
                    variant: FreshlyButtonVariant.secondary,
                    onPressed: () =>
                        ref.read(scanFlowProvider.notifier).rejectOrCancel(),
                  ),
                ],
              ),
            )
          else ...[
            FreshlyCard(
              variant: FreshlyCardVariant.glass,
              borderRadius: FreshlyRadii.heroRadius,
              padding: const EdgeInsets.all(FreshlySpacing.s5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FreshlyEyebrow(
                    'Label Capture',
                    color: FreshlyColors.primary,
                  ),
                  const SizedBox(height: FreshlySpacing.s3),
                  Container(
                    height: 156,
                    decoration: BoxDecoration(
                      color: FreshlyColors.surface,
                      borderRadius: FreshlyRadii.insetRadius,
                      border: Border.all(
                        color: FreshlyColors.border,
                        width: FreshlyElevation.borderWidth,
                      ),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.document_scanner_outlined,
                          size: 44,
                          color: FreshlyColors.primary,
                        ),
                        SizedBox(height: FreshlySpacing.s2),
                        Text(
                          'Center product label & date text clearly',
                          style: TextStyle(
                            color: FreshlyColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: FreshlySpacing.s4),
                  Text(
                    'Capture Tips',
                    style: textTheme.titleSmall,
                  ),
                  const SizedBox(height: FreshlySpacing.s1),
                  Text(
                    '• Include the food name and any printed "Best Before" or "Use By" date.\n'
                    '• Good lighting reduces OCR ambiguity.\n'
                    '• Camera access is optional — manual entry is always available.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: FreshlySpacing.s5),
                  FreshlyPillButton(
                    label: 'Take Photo',
                    icon: Icons.camera_alt_outlined,
                    variant: FreshlyButtonVariant.highlight,
                    trailingArrow: true,
                    expanded: true,
                    onPressed: () =>
                        _pickAndScan(ImageSource.camera, householdId),
                  ),
                  const SizedBox(height: FreshlySpacing.s3),
                  FreshlyPillButton(
                    label: 'Upload from Gallery',
                    icon: Icons.photo_library_outlined,
                    variant: FreshlyButtonVariant.secondary,
                    expanded: true,
                    onPressed: () =>
                        _pickAndScan(ImageSource.gallery, householdId),
                  ),
                ],
              ),
            ),
            if (scanState.stage == ScanStage.review &&
                scanState.session != null) ...[
              const SizedBox(height: FreshlySpacing.s4),
              FreshlyPillButton(
                label: 'Resume Pending Scan Review',
                icon: Icons.rate_review_outlined,
                variant: FreshlyButtonVariant.ink,
                trailingArrow: true,
                expanded: true,
                onPressed: () => context.push('/scan/review'),
              ),
            ],
          ],

          const SizedBox(height: FreshlySpacing.s4),
          FreshlyCard(
            variant: FreshlyCardVariant.solid,
            child: Row(
              children: [
                const Icon(
                  Icons.edit_note_outlined,
                  color: FreshlyColors.primary,
                ),
                const SizedBox(width: FreshlySpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FreshlyEyebrow('Manual Fallback'),
                      const SizedBox(height: 2),
                      Text('Prefer manual entry?', style: textTheme.titleSmall),
                      Text(
                        'Works offline and independently of AI scanning.',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: FreshlySpacing.s2),
                FreshlyPillButton(
                  label: 'Add Manually',
                  variant: FreshlyButtonVariant.secondary,
                  compact: true,
                  onPressed: () => context.push('/inventory/new'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
