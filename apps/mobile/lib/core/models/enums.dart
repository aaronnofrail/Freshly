/// Canonical domain enums aligned 1:1 with `packages/contracts/openapi/openapi.yaml`.

enum InventoryStatus {
  active('ACTIVE', 'Active'),
  depleted('DEPLETED', 'Depleted'),
  archived('ARCHIVED', 'Archived');

  const InventoryStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static InventoryStatus fromApi(String? value) {
    return InventoryStatus.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => InventoryStatus.active,
    );
  }
}

enum TransactionType {
  initialStock('INITIAL_STOCK', 'Initial Stock'),
  consumed('CONSUMED', 'Consumed'),
  wasted('WASTED', 'Wasted'),
  adjusted('ADJUSTED', 'Adjusted'),
  restocked('RESTOCKED', 'Restocked');

  const TransactionType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static TransactionType fromApi(String? value) {
    return TransactionType.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => TransactionType.adjusted,
    );
  }
}

enum WasteReason {
  expired('EXPIRED', 'Expired'),
  qualityDeterioration('QUALITY_DETERIORATION', 'Quality Deterioration'),
  leftover('LEFTOVER', 'Leftover'),
  damaged('DAMAGED', 'Damaged'),
  other('OTHER', 'Other'),
  unknown('UNKNOWN', 'Unknown');

  const WasteReason(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static WasteReason fromApi(String? value) {
    return WasteReason.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => WasteReason.unknown,
    );
  }
}

enum PackageDateType {
  expiration('EXPIRATION', 'Expiration Date'),
  bestBefore('BEST_BEFORE', 'Best Before'),
  useBy('USE_BY', 'Use By'),
  production('PRODUCTION', 'Production Date'),
  packedOn('PACKED_ON', 'Packed On'),
  unknown('UNKNOWN', 'Unknown');

  const PackageDateType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  /// Missing or unrecognized values always normalize to `UNKNOWN`.
  static PackageDateType fromApi(String? value) {
    if (value == null || value.trim().isEmpty) {
      return PackageDateType.unknown;
    }
    return PackageDateType.values.firstWhere(
      (e) => e.apiValue == value.trim().toUpperCase(),
      orElse: () => PackageDateType.unknown,
    );
  }
}

enum ExpiryPriority {
  urgentAttention('URGENT_ATTENTION', 'Urgent Attention'),
  consumeSoon('CONSUME_SOON', 'Consume Soon'),
  normal('NORMAL', 'Normal'),
  unknown('UNKNOWN', 'Unknown');

  const ExpiryPriority(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static ExpiryPriority fromApi(String? value) {
    return ExpiryPriority.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => ExpiryPriority.unknown,
    );
  }
}

enum DateBasis {
  packageDate('PACKAGE_DATE', 'Package Date'),
  openedAt('OPENED_AT', 'Opened Date'),
  purchaseDate('PURCHASE_DATE', 'Purchase Date'),
  productionDate('PRODUCTION_DATE', 'Production Date'),
  estimatedShelfLife('ESTIMATED_SHELF_LIFE', 'Estimated Shelf-Life'),
  none('NONE', 'None');

  const DateBasis(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static DateBasis fromApi(String? value) {
    return DateBasis.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => DateBasis.none,
    );
  }
}

enum HouseholdRole {
  owner('OWNER', 'Owner'),
  member('MEMBER', 'Member');

  const HouseholdRole(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static HouseholdRole fromApi(String? value) {
    return HouseholdRole.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => HouseholdRole.member,
    );
  }
}

enum HouseholdStatus {
  active('ACTIVE', 'Active'),
  archived('ARCHIVED', 'Archived');

  const HouseholdStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static HouseholdStatus fromApi(String? value) {
    return HouseholdStatus.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => HouseholdStatus.active,
    );
  }
}

enum MembershipStatus {
  active('ACTIVE', 'Active'),
  removed('REMOVED', 'Removed'),
  left('LEFT', 'Left');

  const MembershipStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static MembershipStatus fromApi(String? value) {
    return MembershipStatus.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => MembershipStatus.active,
    );
  }
}

enum InvitationStatus {
  pending('PENDING', 'Pending'),
  accepted('ACCEPTED', 'Accepted'),
  rejected('REJECTED', 'Rejected'),
  revoked('REVOKED', 'Revoked'),
  expired('EXPIRED', 'Expired');

  const InvitationStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static InvitationStatus fromApi(String? value) {
    return InvitationStatus.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => InvitationStatus.pending,
    );
  }
}

enum UserStatus {
  active('ACTIVE', 'Active'),
  pendingVerification('PENDING_VERIFICATION', 'Pending Verification'),
  deactivated('DEACTIVATED', 'Deactivated'),
  deleted('DELETED', 'Deleted');

  const UserStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static UserStatus fromApi(String? value) {
    return UserStatus.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => UserStatus.active,
    );
  }
}

enum StorageCondition {
  refrigerated('REFRIGERATED', 'Refrigerated'),
  frozen('FROZEN', 'Frozen'),
  roomTemperature('ROOM_TEMPERATURE', 'Room Temperature'),
  pantry('PANTRY', 'Pantry'),
  other('OTHER', 'Other'),
  unknown('UNKNOWN', 'Unknown');

  const StorageCondition(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static StorageCondition fromApi(String? value) {
    return StorageCondition.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => StorageCondition.unknown,
    );
  }
}

enum StorageLocationType {
  refrigerator('REFRIGERATOR', 'Refrigerator'),
  freezer('FREEZER', 'Freezer'),
  pantry('PANTRY', 'Pantry'),
  cabinet('CABINET', 'Cabinet'),
  roomTemperature('ROOM_TEMPERATURE', 'Room Temperature'),
  other('OTHER', 'Other');

  const StorageLocationType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static StorageLocationType fromApi(String? value) {
    return StorageLocationType.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => StorageLocationType.other,
    );
  }
}

enum EvaluationStatus {
  completed('COMPLETED', 'Completed'),
  unknown('UNKNOWN', 'Unknown'),
  failed('FAILED', 'Failed');

  const EvaluationStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static EvaluationStatus fromApi(String? value) {
    return EvaluationStatus.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => EvaluationStatus.unknown,
    );
  }
}

enum ScanJobStatus {
  queued('QUEUED', 'Queued'),
  processing('PROCESSING', 'Processing'),
  reviewRequired('REVIEW_REQUIRED', 'Review Required'),
  completed('COMPLETED', 'Completed'),
  confirmed('CONFIRMED', 'Confirmed'),
  rejected('REJECTED', 'Rejected'),
  cancelled('CANCELLED', 'Cancelled'),
  failed('FAILED', 'Failed'),
  expired('EXPIRED', 'Expired');

  const ScanJobStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  bool get isTerminal =>
      this == confirmed ||
      this == rejected ||
      this == cancelled ||
      this == failed ||
      this == expired;

  bool get isReadyForReview => this == completed || this == reviewRequired;

  static ScanJobStatus fromApi(String? value) {
    return ScanJobStatus.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => ScanJobStatus.queued,
    );
  }
}

enum NotificationType {
  inventoryAttention('INVENTORY_ATTENTION', 'Inventory Attention'),
  expiryPriorityChanged('EXPIRY_PRIORITY_CHANGED', 'Priority Update'),
  householdInvitation('HOUSEHOLD_INVITATION', 'Household Invitation'),
  scanCompleted('SCAN_COMPLETED', 'Scan Completed'),
  householdActivity('HOUSEHOLD_ACTIVITY', 'Household Activity'),
  account('ACCOUNT', 'Account'),
  system('SYSTEM', 'System');

  const NotificationType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static NotificationType fromApi(String? value) {
    return NotificationType.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => NotificationType.system,
    );
  }
}

enum UnitDimension {
  mass('MASS', 'Mass'),
  volume('VOLUME', 'Volume'),
  count('COUNT', 'Count'),
  package('PACKAGE', 'Package');

  const UnitDimension(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static UnitDimension fromApi(String? value) {
    return UnitDimension.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => UnitDimension.count,
    );
  }
}

enum AnalyticsPeriod {
  d7('7d', '7 Days'),
  d30('30d', '30 Days'),
  d90('90d', '90 Days'),
  custom('custom', 'Custom');

  const AnalyticsPeriod(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static AnalyticsPeriod fromApi(String? value) {
    return AnalyticsPeriod.values.firstWhere(
      (e) => e.apiValue == value,
      orElse: () => AnalyticsPeriod.d30,
    );
  }
}

enum SyncOperationType {
  createInventory('CREATE_INVENTORY', 'Created', 'inventory_item'),
  updateInventory('UPDATE_INVENTORY', 'Updated', 'inventory_item'),
  archiveInventory('ARCHIVE_INVENTORY', 'Archived', 'inventory_item'),
  restoreInventory('RESTORE_INVENTORY', 'Restored', 'inventory_item'),
  recordConsumption('RECORD_CONSUMPTION', 'Consumed', 'inventory_item'),
  recordWaste('RECORD_WASTE', 'Wasted', 'inventory_item'),
  adjustInventory('ADJUST_INVENTORY', 'Adjusted', 'inventory_item'),
  restockInventory('RESTOCK_INVENTORY', 'Restocked', 'inventory_item'),
  createStorageLocation(
      'CREATE_STORAGE_LOCATION', 'Create Storage', 'storage_location'),
  updateStorageLocation(
      'UPDATE_STORAGE_LOCATION', 'Update Storage', 'storage_location'),
  archiveStorageLocation(
      'ARCHIVE_STORAGE_LOCATION', 'Archive Storage', 'storage_location');

  const SyncOperationType(this.apiValue, this.label, this.entityType);
  final String apiValue;
  final String label;
  final String entityType;

  static SyncOperationType fromApi(String? value) {
    return SyncOperationType.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => SyncOperationType.adjustInventory,
    );
  }
}

enum SyncOperationStatus {
  pending('PENDING', 'Pending'),
  syncing('SYNCING', 'Syncing'),
  synced('SYNCED', 'Synced'),
  conflict('CONFLICT', 'Conflict'),
  failed('FAILED', 'Failed');

  const SyncOperationStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static SyncOperationStatus fromApi(String? value) {
    return SyncOperationStatus.values.firstWhere(
      (e) => e.apiValue == value?.toUpperCase(),
      orElse: () => SyncOperationStatus.pending,
    );
  }
}
