import { z } from 'zod';

export const PACKAGE_DATE_TYPES = [
  'EXPIRATION',
  'BEST_BEFORE',
  'USE_BY',
  'PRODUCTION',
  'PACKED_ON',
  'UNKNOWN',
] as const;

export const STORAGE_CONDITIONS = [
  'REFRIGERATED',
  'FROZEN',
  'ROOM_TEMPERATURE',
  'PANTRY',
  'OTHER',
  'UNKNOWN',
] as const;

export const WASTE_REASONS = [
  'EXPIRED',
  'QUALITY_DETERIORATION',
  'LEFTOVER',
  'DAMAGED',
  'OTHER',
  'UNKNOWN',
] as const;

export const STORAGE_LOCATION_TYPES = [
  'REFRIGERATOR',
  'FREEZER',
  'PANTRY',
  'CABINET',
  'ROOM_TEMPERATURE',
  'OTHER',
] as const;

export const loginSchema = z.object({
  email: z.string().trim().email('Please enter a valid email address.'),
  password: z.string().min(1, 'Password is required.'),
});

export const registerSchema = z
  .object({
    display_name: z
      .string()
      .trim()
      .min(1, 'Display name is required.')
      .max(120, 'Display name must be 120 characters or fewer.'),
    email: z.string().trim().email('Please enter a valid email address.'),
    password: z
      .string()
      .min(8, 'Password must be at least 8 characters.')
      .max(128, 'Password must be 128 characters or fewer.'),
    confirm_password: z.string().min(1, 'Please confirm your password.'),
  })
  .refine((data) => data.password === data.confirm_password, {
    message: 'Passwords do not match.',
    path: ['confirm_password'],
  });

export const forgotPasswordSchema = z.object({
  email: z.string().trim().email('Please enter a valid email address.'),
});

export const resetPasswordSchema = z
  .object({
    token: z.string().trim().min(16, 'Reset token must be at least 16 characters.'),
    new_password: z
      .string()
      .min(8, 'New password must be at least 8 characters.')
      .max(128, 'New password must be 128 characters or fewer.'),
    confirm_password: z.string().min(1, 'Please confirm your new password.'),
  })
  .refine((data) => data.new_password === data.confirm_password, {
    message: 'Passwords do not match.',
    path: ['confirm_password'],
  });

export const verifyEmailSchema = z.object({
  token: z.string().trim().min(16, 'Verification token must be at least 16 characters.'),
});

const optionalDateString = z
  .string()
  .trim()
  .optional()
  .or(z.literal(''))
  .refine((val) => !val || /^\d{4}-\d{2}-\d{2}$/.test(val), {
    message: 'Use YYYY-MM-DD format.',
  });

export const inventoryItemFormSchema = z
  .object({
    name: z
      .string()
      .trim()
      .min(1, 'Food name is required.')
      .max(200, 'Food name must be 200 characters or fewer.'),
    category_id: z.string().min(1, 'Please select a food category.'),
    quantity: z.coerce
      .number({ invalid_type_error: 'Quantity must be a valid number.' })
      .positive('Quantity must be greater than zero.'),
    unit: z.string().trim().min(1, 'Please select a measurement unit.'),
    storage_location_id: z.string().optional().or(z.literal('')),
    storage_condition: z.enum(STORAGE_CONDITIONS).default('UNKNOWN'),
    purchase_date: optionalDateString,
    package_date: optionalDateString,
    package_date_type: z.enum(PACKAGE_DATE_TYPES).default('UNKNOWN'),
    opened_at: z.string().optional().or(z.literal('')),
    notes: z.string().max(1000, 'Notes must be 1000 characters or fewer.').optional().or(z.literal('')),
    food_product_id: z.string().optional().or(z.literal('')),
  })
  .refine(
    (data) => {
      if (data.package_date && !data.package_date_type) return false;
      return true;
    },
    {
      message: 'Please specify package date type or select Unknown.',
      path: ['package_date_type'],
    },
  );

export const editInventoryItemSchema = z.object({
  name: z
    .string()
    .trim()
    .min(1, 'Food name is required.')
    .max(200, 'Food name must be 200 characters or fewer.'),
  category_id: z.string().min(1, 'Please select a food category.'),
  storage_location_id: z.string().optional().or(z.literal('')),
  storage_condition: z.enum(STORAGE_CONDITIONS).default('UNKNOWN'),
  purchase_date: optionalDateString,
  package_date: optionalDateString,
  package_date_type: z.enum(PACKAGE_DATE_TYPES).default('UNKNOWN'),
  opened_at: z.string().optional().or(z.literal('')),
  notes: z.string().max(1000, 'Notes must be 1000 characters or fewer.').optional().or(z.literal('')),
});

export function createConsumptionSchema(maxQuantity?: number) {
  return z.object({
    quantity: z.coerce
      .number({ invalid_type_error: 'Enter a valid quantity.' })
      .positive('Consumed quantity must be greater than zero.')
      .refine((val) => maxQuantity === undefined || val <= maxQuantity, {
        message: `Cannot exceed available quantity (${maxQuantity}).`,
      }),
    notes: z.string().max(500, 'Notes must be 500 characters or fewer.').optional().or(z.literal('')),
  });
}

export function createWasteSchema(maxQuantity?: number) {
  return z.object({
    quantity: z.coerce
      .number({ invalid_type_error: 'Enter a valid quantity.' })
      .positive('Wasted quantity must be greater than zero.')
      .refine((val) => maxQuantity === undefined || val <= maxQuantity, {
        message: `Cannot exceed available quantity (${maxQuantity}).`,
      }),
    reason: z.enum(WASTE_REASONS, {
      required_error: 'Please select a waste reason.',
      invalid_type_error: 'Please select a valid waste reason.',
    }),
    notes: z.string().max(500, 'Notes must be 500 characters or fewer.').optional().or(z.literal('')),
  });
}

export const adjustmentSchema = z
  .object({
    transaction_type: z.enum(['ADJUSTED', 'RESTOCKED']),
    quantity_delta: z.coerce
      .number({ invalid_type_error: 'Enter a valid adjustment amount.' })
      .refine((val) => val !== 0, {
        message: 'Adjustment delta cannot be zero.',
      }),
    reason: z.string().max(200, 'Reason must be 200 characters or fewer.').optional().or(z.literal('')),
    notes: z.string().max(500, 'Notes must be 500 characters or fewer.').optional().or(z.literal('')),
  })
  .refine(
    (data) => data.transaction_type !== 'RESTOCKED' || data.quantity_delta > 0,
    {
      message: 'Restock quantity must be positive.',
      path: ['quantity_delta'],
    },
  );

export const confirmScanSchema = inventoryItemFormSchema;

export const createHouseholdSchema = z.object({
  name: z
    .string()
    .trim()
    .min(1, 'Household name is required.')
    .max(120, 'Household name must be 120 characters or fewer.'),
  timezone: z.string().trim().min(1, 'Timezone is required.'),
});

export const inviteMemberSchema = z.object({
  invited_email: z.string().trim().email('Please enter a valid email address.'),
  role: z.enum(['OWNER', 'MEMBER']).default('MEMBER'),
});

export const storageLocationSchema = z.object({
  name: z
    .string()
    .trim()
    .min(1, 'Location name is required.')
    .max(100, 'Location name must be 100 characters or fewer.'),
  storage_type: z.enum(STORAGE_LOCATION_TYPES),
});

export const updateProfileSchema = z.object({
  display_name: z
    .string()
    .trim()
    .min(1, 'Display name is required.')
    .max(120, 'Display name must be 120 characters or fewer.'),
});

export const notificationPreferencesSchema = z.object({
  in_app_enabled: z.boolean(),
  push_enabled: z.boolean(),
  expiry_attention_enabled: z.boolean(),
  household_activity_enabled: z.boolean(),
  scan_completed_enabled: z.boolean(),
  reminder_lead_days: z.coerce.number().int().min(0).max(30),
  quiet_hours_start: z
    .string()
    .optional()
    .or(z.literal(''))
    .refine((v) => !v || /^([01]\d|2[0-3]):[0-5]\d$/.test(v), {
      message: 'Use 24-hour HH:MM format.',
    }),
  quiet_hours_end: z
    .string()
    .optional()
    .or(z.literal(''))
    .refine((v) => !v || /^([01]\d|2[0-3]):[0-5]\d$/.test(v), {
      message: 'Use 24-hour HH:MM format.',
    }),
});
