import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/enums.dart';
import '../../core/models/household_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/freshly_repositories.dart';
import '../../core/providers/core_providers.dart';
import 'household_provider.dart';

class HouseholdDetailState {
  const HouseholdDetailState({
    this.household,
    this.members = const [],
    this.invitations = const [],
    this.isLoading = false,
    this.isMutating = false,
    this.errorMessage,
  });

  final Household? household;
  final List<HouseholdMember> members;
  final List<HouseholdInvitation> invitations;
  final bool isLoading;
  final bool isMutating;
  final String? errorMessage;

  HouseholdDetailState copyWith({
    Household? household,
    List<HouseholdMember>? members,
    List<HouseholdInvitation>? invitations,
    bool? isLoading,
    bool? isMutating,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HouseholdDetailState(
      household: household ?? this.household,
      members: members ?? this.members,
      invitations: invitations ?? this.invitations,
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class HouseholdDetailNotifier extends StateNotifier<HouseholdDetailState> {
  HouseholdDetailNotifier({
    required this.householdId,
    required HouseholdRepository repository,
    required HouseholdNotifier householdNotifier,
  })  : _repo = repository,
        _householdNotifier = householdNotifier,
        super(const HouseholdDetailState()) {
    load();
  }

  final String householdId;
  final HouseholdRepository _repo;
  final HouseholdNotifier _householdNotifier;

  Future<void> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final household = await _repo.getHousehold(householdId);
      final members = await _repo.listMembers(householdId);
      var invitations = const <HouseholdInvitation>[];
      try {
        invitations = await _repo.listInvitations(householdId);
      } on ApiException {
        // Non-owners may not be permitted to list invitations; keep empty gracefully.
      }
      state = HouseholdDetailState(
        household: household,
        members: members,
        invitations: invitations,
        isLoading: false,
      );
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    }
  }

  Future<bool> updateDetails({
    required String name,
    required String timezone,
  }) async {
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      final updated = await _repo.updateHousehold(
        householdId,
        name: name,
        timezone: timezone,
      );
      state = state.copyWith(household: updated, isMutating: false);
      await _householdNotifier.loadHouseholds();
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> inviteMember({
    required String email,
    HouseholdRole role = HouseholdRole.member,
  }) async {
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      final invitation = await _repo.createInvitation(
        householdId: householdId,
        invitedEmail: email,
        role: role,
      );
      state = state.copyWith(
        invitations: [invitation, ...state.invitations],
        isMutating: false,
      );
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> revokeInvitation(String invitationId) async {
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      await _repo.revokeInvitation(
        householdId: householdId,
        invitationId: invitationId,
      );
      state = state.copyWith(
        invitations:
            state.invitations.where((i) => i.id != invitationId).toList(),
        isMutating: false,
      );
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> updateMemberRole({
    required String userId,
    required HouseholdRole role,
  }) async {
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      final updated = await _repo.updateMemberRole(
        householdId: householdId,
        userId: userId,
        role: role,
      );
      state = state.copyWith(
        members: state.members
            .map((m) => m.userId == userId ? updated : m)
            .toList(),
        isMutating: false,
      );
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> removeMember(String userId) async {
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      await _repo.removeMember(householdId: householdId, userId: userId);
      state = state.copyWith(
        members: state.members.where((m) => m.userId != userId).toList(),
        isMutating: false,
      );
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> archiveHousehold() async {
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      await _repo.archiveHousehold(householdId);
      await _householdNotifier.loadHouseholds();
      state = state.copyWith(isMutating: false);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isMutating: false, errorMessage: e.message);
      return false;
    }
  }
}

final householdDetailProvider = StateNotifierProvider.autoDispose
    .family<HouseholdDetailNotifier, HouseholdDetailState, String>(
  (ref, householdId) {
    return HouseholdDetailNotifier(
      householdId: householdId,
      repository: ref.watch(householdRepositoryProvider),
      householdNotifier: ref.watch(householdProvider.notifier),
    );
  },
);
