import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/auth_models.dart';
import '../core/models/feature_models.dart';
import '../core/models/household_models.dart';
import '../core/models/inventory_models.dart';
import 'preview_fixtures.dart';

class PreviewSessionState {
  const PreviewSessionState({
    required this.households,
    required this.activeHouseholdId,
    required this.inventoryItems,
    required this.notifications,
    required this.user,
  });

  factory PreviewSessionState.initial() {
    return PreviewSessionState(
      households: List.unmodifiable(previewHouseholds),
      activeHouseholdId: previewHouseholdId,
      inventoryItems: List.unmodifiable(previewInventoryItems),
      notifications: List.unmodifiable(previewNotifications),
      user: previewUser,
    );
  }

  final List<Household> households;
  final String activeHouseholdId;
  final List<InventoryItem> inventoryItems;
  final List<AppNotification> notifications;
  final User user;

  Household? get activeHousehold {
    for (final household in households) {
      if (household.id == activeHouseholdId) return household;
    }
    return null;
  }

  PreviewSessionState copyWith({
    List<Household>? households,
    String? activeHouseholdId,
    List<InventoryItem>? inventoryItems,
    List<AppNotification>? notifications,
    User? user,
  }) {
    return PreviewSessionState(
      households: households ?? this.households,
      activeHouseholdId: activeHouseholdId ?? this.activeHouseholdId,
      inventoryItems: inventoryItems ?? this.inventoryItems,
      notifications: notifications ?? this.notifications,
      user: user ?? this.user,
    );
  }
}

class PreviewSessionNotifier extends StateNotifier<PreviewSessionState> {
  PreviewSessionNotifier() : super(PreviewSessionState.initial());

  PreviewSessionState get snapshot => state;

  void selectHousehold(String householdId) {
    if (!state.households.any((household) => household.id == householdId)) {
      throw ArgumentError.value(
          householdId, 'householdId', 'Unknown preview household');
    }
    state = state.copyWith(activeHouseholdId: householdId);
  }

  void upsertHousehold(Household household) {
    final nextHouseholds = state.households
        .where((existing) => existing.id != household.id)
        .toList()
      ..add(household);
    state = state.copyWith(households: List.unmodifiable(nextHouseholds));
  }

  void upsertInventoryItem(InventoryItem item) {
    final nextItems = state.inventoryItems
        .where((existing) => existing.id != item.id)
        .toList()
      ..add(item);
    state = state.copyWith(inventoryItems: List.unmodifiable(nextItems));
  }

  void markNotificationRead(String notificationId) {
    var found = false;
    final now = DateTime.utc(2026, 12, 2);
    final nextNotifications = state.notifications.map((notification) {
      if (notification.id != notificationId) return notification;
      found = true;
      return notification.copyWith(readAt: now);
    }).toList();

    if (!found) {
      throw ArgumentError.value(
        notificationId,
        'notificationId',
        'Unknown preview notification',
      );
    }
    state = state.copyWith(notifications: List.unmodifiable(nextNotifications));
  }

  void reset() {
    state = PreviewSessionState.initial();
  }
}

final previewSessionProvider =
    StateNotifierProvider<PreviewSessionNotifier, PreviewSessionState>((ref) {
  return PreviewSessionNotifier();
});
