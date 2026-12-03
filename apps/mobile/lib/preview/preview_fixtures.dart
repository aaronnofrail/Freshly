import '../core/models/auth_models.dart';
import '../core/models/enums.dart';
import '../core/models/feature_models.dart';
import '../core/models/household_models.dart';
import '../core/models/inventory_models.dart';

const previewUserId = 'preview-user';
const previewHouseholdId = 'preview-household';
const previewSecondHouseholdId = 'preview-cabin';
const previewInventoryItemId = 'preview-milk';
const previewUnreadNotificationId = 'preview-notification-unread';
const previewAuthDisplayName = 'Arundaffa Nahara';
const previewAuthEmail = 'arundaffa@freshly.demo';
const previewAuthPassword = 'FreshlyDemo123!';

final previewUser = User(
  id: previewUserId,
  email: previewAuthEmail,
  displayName: previewAuthDisplayName,
  emailVerified: true,
  status: UserStatus.active,
  createdAt: DateTime.utc(2025, 1, 1),
  updatedAt: DateTime.utc(2025, 1, 1),
);

final previewHouseholds = <Household>[
  Household(
    id: previewHouseholdId,
    name: 'Maple Street Kitchen',
    timezone: 'Asia/Jakarta',
    createdBy: previewUserId,
    status: HouseholdStatus.active,
    myRole: HouseholdRole.owner,
    memberCount: 3,
    createdAt: DateTime.utc(2025, 1, 1),
    updatedAt: DateTime.utc(2025, 1, 1),
  ),
  Household(
    id: previewSecondHouseholdId,
    name: 'Weekend Cabin',
    timezone: 'Asia/Jakarta',
    createdBy: previewUserId,
    status: HouseholdStatus.active,
    myRole: HouseholdRole.member,
    memberCount: 2,
    createdAt: DateTime.utc(2025, 2, 1),
    updatedAt: DateTime.utc(2025, 2, 1),
  ),
];

final previewFoodCategories = <FoodCategory>[
  const FoodCategory(
    id: 'preview-category-dairy',
    slug: 'dairy',
    name: 'Dairy',
  ),
  const FoodCategory(
    id: 'preview-category-produce',
    slug: 'produce',
    name: 'Produce',
  ),
  const FoodCategory(
    id: 'preview-category-pantry',
    slug: 'pantry',
    name: 'Pantry',
  ),
];

final previewMeasurementUnits = <MeasurementUnit>[
  const MeasurementUnit(
    code: 'piece',
    name: 'Piece',
    dimension: UnitDimension.count,
  ),
  const MeasurementUnit(
    code: 'g',
    name: 'Gram',
    dimension: UnitDimension.mass,
  ),
  const MeasurementUnit(
    code: 'ml',
    name: 'Milliliter',
    dimension: UnitDimension.volume,
  ),
];

final previewStorageLocations = <StorageLocation>[
  StorageLocation(
    id: 'preview-location-fridge',
    householdId: previewHouseholdId,
    name: 'Fridge',
    storageType: StorageLocationType.refrigerator,
    createdAt: DateTime.utc(2025, 1, 1),
    updatedAt: DateTime.utc(2025, 1, 1),
  ),
  StorageLocation(
    id: 'preview-location-pantry',
    householdId: previewHouseholdId,
    name: 'Pantry',
    storageType: StorageLocationType.pantry,
    createdAt: DateTime.utc(2025, 1, 1),
    updatedAt: DateTime.utc(2025, 1, 1),
  ),
];

final previewInventoryItems = <InventoryItem>[
  InventoryItem(
    id: previewInventoryItemId,
    householdId: previewHouseholdId,
    name: 'Oat Milk',
    categoryId: 'preview-category-dairy',
    categoryName: 'Dairy',
    quantity: 2,
    unit: 'carton',
    storageLocationId: 'preview-location-fridge',
    storageLocationName: 'Fridge',
    storageCondition: StorageCondition.refrigerated,
    packageDate: '2026-12-07',
    packageDateType: PackageDateType.bestBefore,
    status: InventoryStatus.active,
    priority: ExpiryPriority.urgentAttention,
    version: 1,
    createdBy: previewUserId,
    createdAt: DateTime.utc(2026, 11, 25),
    updatedAt: DateTime.utc(2026, 11, 25),
  ),
  InventoryItem(
    id: 'preview-spinach',
    householdId: previewHouseholdId,
    name: 'Baby Spinach',
    categoryId: 'preview-category-produce',
    categoryName: 'Produce',
    quantity: 1,
    unit: 'bag',
    storageLocationId: 'preview-location-fridge',
    storageLocationName: 'Fridge',
    storageCondition: StorageCondition.refrigerated,
    packageDate: '2026-12-09',
    packageDateType: PackageDateType.useBy,
    status: InventoryStatus.active,
    priority: ExpiryPriority.consumeSoon,
    version: 1,
    createdBy: previewUserId,
    createdAt: DateTime.utc(2026, 11, 30),
    updatedAt: DateTime.utc(2026, 11, 30),
  ),
  InventoryItem(
    id: 'preview-pasta',
    householdId: previewHouseholdId,
    name: 'Penne Pasta',
    categoryId: 'preview-category-pantry',
    categoryName: 'Pantry',
    quantity: 500,
    unit: 'g',
    storageLocationId: 'preview-location-pantry',
    storageLocationName: 'Pantry',
    storageCondition: StorageCondition.pantry,
    status: InventoryStatus.active,
    priority: ExpiryPriority.normal,
    version: 1,
    createdBy: previewUserId,
    createdAt: DateTime.utc(2026, 11, 20),
    updatedAt: DateTime.utc(2026, 11, 20),
  ),
];

final previewNotifications = <AppNotification>[
  AppNotification(
    id: previewUnreadNotificationId,
    userId: previewUserId,
    householdId: previewHouseholdId,
    notificationType: NotificationType.inventoryAttention,
    title: 'Use your oat milk soon',
    message: 'Oat Milk is approaching its best-before date.',
    referenceType: 'inventory_item',
    referenceId: previewInventoryItemId,
    createdAt: DateTime.utc(2026, 12, 1),
  ),
  AppNotification(
    id: 'preview-notification-read',
    userId: previewUserId,
    householdId: previewHouseholdId,
    notificationType: NotificationType.householdActivity,
    title: 'Household is ready',
    message: 'Your household inventory has been updated.',
    readAt: DateTime.utc(2026, 11, 30),
    createdAt: DateTime.utc(2026, 11, 30),
  ),
];
