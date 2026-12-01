import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../core/models/enums.dart';
import '../../core/models/feature_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/freshly_repositories.dart';
import '../../core/providers/core_providers.dart';
import '../dashboard/dashboard_provider.dart';
import '../inventory/inventory_provider.dart';

enum ScanStage {
  idle,
  uploading,
  analyzing,
  review,
  confirming,
  error,
}

class ScanFlowState {
  const ScanFlowState({
    this.stage = ScanStage.idle,
    this.imagePath,
    this.session,
    this.selectedCandidateIndex = 0,
    this.statusMessage,
    this.errorMessage,
  });

  final ScanStage stage;
  final String? imagePath;
  final ScanSessionDetail? session;
  final int selectedCandidateIndex;
  final String? statusMessage;
  final String? errorMessage;

  bool get isBusy =>
      stage == ScanStage.uploading ||
      stage == ScanStage.analyzing ||
      stage == ScanStage.confirming;

  List<ScanCandidate> get candidates => session?.candidates ?? const [];

  ScanCandidate? get selectedCandidate {
    if (candidates.isEmpty) return null;
    if (selectedCandidateIndex < 0 ||
        selectedCandidateIndex >= candidates.length) {
      return candidates.first;
    }
    return candidates[selectedCandidateIndex];
  }

  ScanFlowState copyWith({
    ScanStage? stage,
    String? imagePath,
    bool clearImagePath = false,
    ScanSessionDetail? session,
    bool clearSession = false,
    int? selectedCandidateIndex,
    String? statusMessage,
    bool clearStatus = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ScanFlowState(
      stage: stage ?? this.stage,
      imagePath: clearImagePath ? null : (imagePath ?? this.imagePath),
      session: clearSession ? null : (session ?? this.session),
      selectedCandidateIndex:
          selectedCandidateIndex ?? this.selectedCandidateIndex,
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ScanFlowNotifier extends StateNotifier<ScanFlowState> {
  ScanFlowNotifier({
    required ScanRepository repository,
    required Ref ref,
    this.pollInterval = const Duration(milliseconds: 800),
    this.maxPollAttempts = 15,
  })  : _repo = repository,
        _ref = ref,
        super(const ScanFlowState());

  final ScanRepository _repo;
  final Ref _ref;
  final Duration pollInterval;
  final int maxPollAttempts;

  bool _cancelled = false;

  Future<bool> startScanFromFile({
    required String householdId,
    required File imageFile,
  }) async {
    _cancelled = false;
    final filename = p.basename(imageFile.path);
    final contentType = _detectContentType(filename);
    final fileSizeBytes = await imageFile.length();

    if (fileSizeBytes <= 0 || fileSizeBytes > 10 * 1024 * 1024) {
      state = ScanFlowState(
        stage: ScanStage.error,
        imagePath: imageFile.path,
        errorMessage:
            'Image must be between 1 byte and 10 MB. Try another photo or add manually.',
      );
      return false;
    }

    state = ScanFlowState(
      stage: ScanStage.uploading,
      imagePath: imageFile.path,
      statusMessage: 'Creating scan session and uploading image...',
    );

    try {
      final created = await _repo.createSession(
        householdId: householdId,
        contentType: contentType,
        fileSizeBytes: fileSizeBytes,
        filename: filename,
      );
      if (_cancelled) return false;

      await _repo.uploadImage(
        sessionId: created.scanSessionId,
        imageFile: imageFile,
        filename: filename,
      );
      if (_cancelled) return false;

      state = state.copyWith(
        stage: ScanStage.analyzing,
        statusMessage: 'Running OCR and food recognition...',
      );

      await _repo.triggerAnalyze(created.scanSessionId);
      if (_cancelled) return false;

      ScanSessionDetail? detail;
      for (var attempt = 0; attempt < maxPollAttempts; attempt++) {
        if (_cancelled) return false;
        detail = await _repo.getSession(created.scanSessionId);
        if (detail.status.isReadyForReview) {
          state = state.copyWith(
            stage: ScanStage.review,
            session: detail,
            selectedCandidateIndex: 0,
            clearStatus: true,
            clearError: true,
          );
          return true;
        }
        if (detail.status.isTerminal) {
          state = state.copyWith(
            stage: ScanStage.error,
            session: detail,
            clearStatus: true,
            errorMessage: detail.errorCode != null
                ? 'Scan failed (${detail.errorCode}). You can retry or enter the item manually.'
                : 'Scan could not complete (${detail.status.label}). Try again or enter manually.',
          );
          return false;
        }
        await Future<void>.delayed(pollInterval);
      }

      // Timed out polling: keep session in review/error state with retry option.
      state = state.copyWith(
        stage: ScanStage.error,
        session: detail,
        clearStatus: true,
        errorMessage:
            'Scan analysis is taking longer than expected. Tap Retry Check or enter the item manually.',
      );
      return false;
    } on ApiException catch (e) {
      state = state.copyWith(
        stage: ScanStage.error,
        clearStatus: true,
        errorMessage: e.isNetworkError
            ? 'AI scanning requires an active internet connection. Use manual entry while offline.'
            : e.message,
      );
      return false;
    }
  }

  Future<bool> loadSession(String sessionId) async {
    state = state.copyWith(
      stage: ScanStage.analyzing,
      statusMessage: 'Loading scan results...',
      clearError: true,
    );
    try {
      final detail = await _repo.getSession(sessionId);
      if (detail.status.isReadyForReview) {
        state = state.copyWith(
          stage: ScanStage.review,
          session: detail,
          selectedCandidateIndex: 0,
          clearStatus: true,
        );
        return true;
      }
      state = state.copyWith(
        stage: ScanStage.error,
        session: detail,
        clearStatus: true,
        errorMessage:
            'Scan status is ${detail.status.label} and is not ready for review.',
      );
      return false;
    } on ApiException catch (e) {
      state = state.copyWith(
        stage: ScanStage.error,
        clearStatus: true,
        errorMessage: e.message,
      );
      return false;
    }
  }

  void selectCandidate(int index) {
    if (index < 0 || index >= state.candidates.length) return;
    state = state.copyWith(selectedCandidateIndex: index);
  }

  Future<ConfirmScanResult?> confirmCandidate({
    required String householdId,
    String? candidateId,
    required String name,
    required String categoryId,
    required double quantity,
    required String unit,
    String? storageLocationId,
    StorageCondition storageCondition = StorageCondition.unknown,
    String? purchaseDate,
    String? packageDate,
    PackageDateType packageDateType = PackageDateType.unknown,
    String? notes,
  }) async {
    final sessionId = state.session?.scanSessionId;
    if (sessionId == null) {
      state = state.copyWith(
        errorMessage: 'No active scan session to confirm.',
      );
      return null;
    }

    state = state.copyWith(stage: ScanStage.confirming, clearError: true);
    try {
      final result = await _repo.confirmScan(
        sessionId: sessionId,
        candidateId: candidateId,
        name: name,
        categoryId: categoryId,
        quantity: quantity,
        unit: unit,
        storageLocationId: storageLocationId,
        storageCondition: storageCondition,
        purchaseDate: purchaseDate,
        packageDate: packageDate,
        packageDateType: packageDateType,
        notes: notes,
      );
      _ref.invalidate(inventoryListProvider(householdId));
      _ref.invalidate(dashboardProvider(householdId));
      state = const ScanFlowState(stage: ScanStage.idle);
      return result;
    } on ApiException catch (e) {
      state = state.copyWith(
        stage: ScanStage.review,
        errorMessage: e.message,
      );
      return null;
    }
  }

  Future<void> rejectOrCancel() async {
    _cancelled = true;
    final sessionId = state.session?.scanSessionId;
    if (sessionId != null) {
      try {
        await _repo.cancelSession(sessionId);
      } on ApiException {
        // Best-effort cancellation on server.
      }
    }
    state = const ScanFlowState(stage: ScanStage.idle);
  }

  void reset() {
    _cancelled = true;
    state = const ScanFlowState(stage: ScanStage.idle);
  }

  static String _detectContentType(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }
}

final scanFlowProvider =
    StateNotifierProvider<ScanFlowNotifier, ScanFlowState>((ref) {
  return ScanFlowNotifier(
    repository: ref.watch(scanRepositoryProvider),
    ref: ref,
  );
});
