import type {
  DateBasis,
  ExpiryPriority,
  NotificationType,
  PackageDateType,
  StorageCondition,
  StorageLocationType,
  TransactionType,
  WasteReason,
} from '@/lib/api/types';

export function formatDateOnly(dateStr?: string | null): string {
  if (!dateStr) return 'Not set';
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(dateStr.trim());
  if (match) {
    const year = Number(match[1]);
    const month = Number(match[2]) - 1;
    const day = Number(match[3]);
    const dt = new Date(Date.UTC(year, month, day));
    return new Intl.DateTimeFormat('en-US', {
      year: 'numeric',
      month: 'short',
      day: 'numeric',
      timeZone: 'UTC',
    }).format(dt);
  }
  return formatDateTime(dateStr);
}

export function formatDateTime(isoStr?: string | null, timeZone?: string): string {
  if (!isoStr) return 'Not available';
  const dt = new Date(isoStr);
  if (Number.isNaN(dt.getTime())) return isoStr;
  try {
    return new Intl.DateTimeFormat('en-US', {
      year: 'numeric',
      month: 'short',
      day: 'numeric',
      hour: '2-digit',
      minute: '2-digit',
      ...(timeZone ? { timeZone } : {}),
    }).format(dt);
  } catch {
    return dt.toISOString();
  }
}

export const PACKAGE_DATE_TYPE_LABELS: Record<PackageDateType, string> = {
  EXPIRATION: 'Expiration Date',
  BEST_BEFORE: 'Best Before',
  USE_BY: 'Use By',
  PRODUCTION: 'Production Date',
  PACKED_ON: 'Packed On',
  UNKNOWN: 'Unknown / Unclear',
};

export const STORAGE_CONDITION_LABELS: Record<StorageCondition, string> = {
  REFRIGERATED: 'Refrigerated',
  FROZEN: 'Frozen',
  ROOM_TEMPERATURE: 'Room Temperature',
  PANTRY: 'Pantry',
  OTHER: 'Other',
  UNKNOWN: 'Unknown',
};

export const STORAGE_LOCATION_TYPE_LABELS: Record<StorageLocationType, string> = {
  REFRIGERATOR: 'Refrigerator',
  FREEZER: 'Freezer',
  PANTRY: 'Pantry',
  CABINET: 'Cabinet',
  ROOM_TEMPERATURE: 'Room Temperature',
  OTHER: 'Other',
};

export const WASTE_REASON_LABELS: Record<WasteReason, string> = {
  EXPIRED: 'Expired / Past Date',
  QUALITY_DETERIORATION: 'Quality Deterioration / Spoiled',
  LEFTOVER: 'Leftover Unused',
  DAMAGED: 'Damaged Packaging or Spilled',
  OTHER: 'Other',
  UNKNOWN: 'Unknown',
};

export const TRANSACTION_TYPE_LABELS: Record<TransactionType, string> = {
  INITIAL_STOCK: 'Initial Stock',
  CONSUMED: 'Consumed',
  WASTED: 'Wasted / Discarded',
  ADJUSTED: 'Adjusted',
  RESTOCKED: 'Restocked',
};

export const DATE_BASIS_LABELS: Record<DateBasis, string> = {
  PACKAGE_DATE: 'Printed Package Date',
  OPENED_AT: 'Opened Date',
  PURCHASE_DATE: 'Purchase Date',
  PRODUCTION_DATE: 'Production Date',
  ESTIMATED_SHELF_LIFE: 'Estimated Shelf-Life Rule',
  NONE: 'None Available',
};

export const PRIORITY_LABELS: Record<ExpiryPriority, string> = {
  URGENT_ATTENTION: 'Urgent Attention',
  CONSUME_SOON: 'Consume Soon',
  NORMAL: 'Normal',
  UNKNOWN: 'Unknown',
};

export const NOTIFICATION_TYPE_LABELS: Record<NotificationType, string> = {
  INVENTORY_ATTENTION: 'Inventory Attention',
  EXPIRY_PRIORITY_CHANGED: 'Priority Update',
  HOUSEHOLD_INVITATION: 'Household Invitation',
  SCAN_COMPLETED: 'Scan Complete',
  HOUSEHOLD_ACTIVITY: 'Household Activity',
  ACCOUNT: 'Account',
  SYSTEM: 'System',
};
