import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freshly_mobile/core/models/enums.dart';
import 'package:freshly_mobile/core/providers/core_providers.dart';
import 'package:freshly_mobile/core/storage/token_storage.dart';
import 'package:freshly_mobile/features/auth/auth_provider.dart';
import 'package:freshly_mobile/features/households/household_provider.dart';
import 'package:freshly_mobile/features/inventory/inventory_provider.dart';
import 'package:freshly_mobile/features/notifications/notifications_provider.dart';
import 'package:freshly_mobile/preview/preview_fixtures.dart';
import 'package:freshly_mobile/preview/preview_overrides.dart';
import 'package:freshly_mobile/preview/preview_session.dart';

void main() {
  test('preview providers expose fixture state without platform storage',
      () async {
    final container = ProviderContainer(
      overrides: buildFreshlyPreviewOverrides(),
    );
    addTearDown(container.dispose);

    expect(container.read(authProvider).user?.id, previewUserId);
    expect(
      container.read(householdProvider).activeHousehold?.id,
      previewHouseholdId,
    );

    final inventoryNotifier =
        container.read(inventoryListProvider(previewHouseholdId).notifier);
    await inventoryNotifier.load();
    expect(
      container.read(inventoryListProvider(previewHouseholdId)).items,
      isNotEmpty,
    );

    final notificationsSubscription =
        container.listen(notificationsProvider, (_, __) {});
    addTearDown(notificationsSubscription.close);
    final notificationsNotifier =
        container.read(notificationsProvider.notifier);
    await notificationsNotifier.load();
    expect(
      container.read(notificationsProvider).notifications,
      isNotEmpty,
    );
  });

  test('preview inventory repository mutates only local session state',
      () async {
    final container = ProviderContainer(
      overrides: buildFreshlyPreviewOverrides(),
    );
    addTearDown(container.dispose);
    final session = container.read(previewSessionProvider.notifier);
    final item = previewInventoryItems.first;
    final repository = container.read(inventoryRepositoryProvider);
    final result = await repository.recordConsumption(
      item: item,
      actorUserId: previewUserId,
      quantity: 1,
    );

    expect(
      container
          .read(previewSessionProvider)
          .inventoryItems
          .singleWhere((fixture) => fixture.id == item.id)
          .quantity,
      item.quantity - 1,
    );
    expect(result.item.quantity, item.quantity - 1);
    expect(
      container.read(tokenStorageProvider),
      isA<InMemoryTokenStorage>(),
    );
    expect(session.snapshot.inventoryItems,
        hasLength(previewInventoryItems.length));
  });

  test('preview feature methods do not call production API', () async {
    final container = ProviderContainer(
      overrides: buildFreshlyPreviewOverrides(),
    );
    addTearDown(container.dispose);

    final categories = await container.read(foodCategoriesProvider.future);
    final units = await container.read(measurementUnitsProvider.future);
    final notificationPreferences =
        await container.read(notificationRepositoryProvider).getPreferences();

    expect(categories, isNotEmpty);
    expect(units.any((unit) => unit.dimension == UnitDimension.count), isTrue);
    expect(notificationPreferences.userId, previewUserId);
  });
}
