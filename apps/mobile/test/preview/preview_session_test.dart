import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freshly_mobile/preview/preview_fixtures.dart';
import 'package:freshly_mobile/preview/preview_session.dart';

void main() {
  test('preview session starts with local household and inventory fixtures',
      () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final state = container.read(previewSessionProvider);

    expect(state.activeHousehold?.id, previewHouseholdId);
    expect(
      state.inventoryItems.any((item) => item.id == previewInventoryItemId),
      isTrue,
    );
    expect(state.user.id, previewUserId);
  });

  test('selecting a household updates only the preview session', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container
        .read(previewSessionProvider.notifier)
        .selectHousehold(previewSecondHouseholdId);

    expect(
      container.read(previewSessionProvider).activeHousehold?.id,
      previewSecondHouseholdId,
    );
  });

  test('upserting inventory replaces the matching local fixture', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final changedItem = previewInventoryItems.first.copyWith(quantity: 4);

    container
        .read(previewSessionProvider.notifier)
        .upsertInventoryItem(changedItem);

    final state = container.read(previewSessionProvider);
    expect(state.inventoryItems, hasLength(previewInventoryItems.length));
    expect(
      state.inventoryItems
          .singleWhere((item) => item.id == changedItem.id)
          .quantity,
      4,
    );
  });

  test('marking notification read updates the local fixture', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container
        .read(previewSessionProvider.notifier)
        .markNotificationRead(previewUnreadNotificationId);

    expect(
      container
          .read(previewSessionProvider)
          .notifications
          .singleWhere((item) => item.id == previewUnreadNotificationId)
          .isRead,
      isTrue,
    );
  });

  test('reset restores the initial preview fixtures', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(previewSessionProvider.notifier);
    notifier.selectHousehold(previewSecondHouseholdId);
    notifier.markNotificationRead(previewUnreadNotificationId);

    notifier.reset();

    final state = container.read(previewSessionProvider);
    expect(state.activeHousehold?.id, previewHouseholdId);
    expect(
      state.notifications
          .singleWhere((item) => item.id == previewUnreadNotificationId)
          .isRead,
      isFalse,
    );
  });
}
