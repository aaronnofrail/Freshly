import 'enums.dart';

class Household {
  const Household({
    required this.id,
    required this.name,
    required this.timezone,
    required this.createdBy,
    required this.status,
    this.myRole,
    this.memberCount,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final String timezone;
  final String createdBy;
  final HouseholdStatus status;
  final HouseholdRole? myRole;
  final int? memberCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isOwner => myRole == HouseholdRole.owner;

  factory Household.fromJson(Map<String, dynamic> json) {
    return Household(
      id: json['id'] as String,
      name: json['name'] as String,
      timezone: json['timezone'] as String? ?? 'UTC',
      createdBy: json['created_by'] as String? ?? '',
      status: HouseholdStatus.fromApi(json['status'] as String?),
      myRole: json['my_role'] != null
          ? HouseholdRole.fromApi(json['my_role'] as String?)
          : null,
      memberCount: (json['member_count'] as num?)?.toInt(),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      deletedAt: json['deleted_at'] != null
          ? DateTime.tryParse(json['deleted_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'timezone': timezone,
      'created_by': createdBy,
      'status': status.apiValue,
      'my_role': myRole?.apiValue,
      'member_count': memberCount,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'deleted_at': deletedAt?.toUtc().toIso8601String(),
    };
  }
}

class HouseholdMember {
  const HouseholdMember({
    required this.id,
    required this.householdId,
    required this.userId,
    this.displayName,
    this.email,
    this.avatarUrl,
    required this.role,
    required this.membershipStatus,
    required this.joinedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String householdId;
  final String userId;
  final String? displayName;
  final String? email;
  final String? avatarUrl;
  final HouseholdRole role;
  final MembershipStatus membershipStatus;
  final DateTime joinedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory HouseholdMember.fromJson(Map<String, dynamic> json) {
    return HouseholdMember(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      userId: json['user_id'] as String,
      displayName: json['display_name'] as String?,
      email: json['email'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      role: HouseholdRole.fromApi(json['role'] as String?),
      membershipStatus:
          MembershipStatus.fromApi(json['membership_status'] as String?),
      joinedAt: DateTime.tryParse(json['joined_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class HouseholdInvitation {
  const HouseholdInvitation({
    required this.id,
    required this.householdId,
    this.householdName,
    required this.invitedEmail,
    required this.invitedBy,
    required this.role,
    required this.status,
    required this.expiresAt,
    this.acceptedAt,
    required this.createdAt,
  });

  final String id;
  final String householdId;
  final String? householdName;
  final String invitedEmail;
  final String invitedBy;
  final HouseholdRole role;
  final InvitationStatus status;
  final DateTime expiresAt;
  final DateTime? acceptedAt;
  final DateTime createdAt;

  factory HouseholdInvitation.fromJson(Map<String, dynamic> json) {
    return HouseholdInvitation(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      householdName: json['household_name'] as String?,
      invitedEmail: json['invited_email'] as String,
      invitedBy: json['invited_by'] as String,
      role: HouseholdRole.fromApi(json['role'] as String?),
      status: InvitationStatus.fromApi(json['status'] as String?),
      expiresAt: DateTime.tryParse(json['expires_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      acceptedAt: json['accepted_at'] != null
          ? DateTime.tryParse(json['accepted_at'] as String)
          : null,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class StorageLocation {
  const StorageLocation({
    required this.id,
    required this.householdId,
    required this.name,
    required this.storageType,
    required this.createdAt,
    required this.updatedAt,
    this.archivedAt,
  });

  final String id;
  final String householdId;
  final String name;
  final StorageLocationType storageType;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? archivedAt;

  bool get isArchived => archivedAt != null;

  factory StorageLocation.fromJson(Map<String, dynamic> json) {
    return StorageLocation(
      id: json['id'] as String,
      householdId: json['household_id'] as String,
      name: json['name'] as String,
      storageType: StorageLocationType.fromApi(json['storage_type'] as String?),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      archivedAt: json['archived_at'] != null
          ? DateTime.tryParse(json['archived_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'household_id': householdId,
      'name': name,
      'storage_type': storageType.apiValue,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'archived_at': archivedAt?.toUtc().toIso8601String(),
    };
  }
}

class FoodCategory {
  const FoodCategory({
    required this.id,
    this.parentId,
    required this.slug,
    required this.name,
    this.sortOrder = 0,
  });

  final String id;
  final String? parentId;
  final String slug;
  final String name;
  final int sortOrder;

  factory FoodCategory.fromJson(Map<String, dynamic> json) {
    return FoodCategory(
      id: json['id'] as String,
      parentId: json['parent_id'] as String?,
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'parent_id': parentId,
      'slug': slug,
      'name': name,
      'sort_order': sortOrder,
    };
  }
}

class MeasurementUnit {
  const MeasurementUnit({
    required this.code,
    required this.name,
    required this.dimension,
  });

  final String code;
  final String name;
  final UnitDimension dimension;

  factory MeasurementUnit.fromJson(Map<String, dynamic> json) {
    return MeasurementUnit(
      code: json['code'] as String,
      name: json['name'] as String,
      dimension: UnitDimension.fromApi(json['dimension'] as String?),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'code': code,
      'name': name,
      'dimension': dimension.apiValue,
    };
  }
}

class FoodProduct {
  const FoodProduct({
    required this.id,
    required this.categoryId,
    required this.name,
    this.brand,
    this.description,
    this.defaultUnitCode,
    this.status = 'ACTIVE',
  });

  final String id;
  final String categoryId;
  final String name;
  final String? brand;
  final String? description;
  final String? defaultUnitCode;
  final String status;

  factory FoodProduct.fromJson(Map<String, dynamic> json) {
    return FoodProduct(
      id: json['id'] as String,
      categoryId: json['category_id'] as String,
      name: json['name'] as String,
      brand: json['brand'] as String?,
      description: json['description'] as String?,
      defaultUnitCode: json['default_unit_code'] as String?,
      status: json['status'] as String? ?? 'ACTIVE',
    );
  }
}
