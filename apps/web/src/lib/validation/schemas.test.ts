import { describe, expect, it } from 'vitest';
import {
  adjustmentSchema,
  createConsumptionSchema,
  createHouseholdSchema,
  createWasteSchema,
  inventoryItemFormSchema,
  inviteMemberSchema,
  loginSchema,
  notificationPreferencesSchema,
  registerSchema,
  storageLocationSchema,
  updateProfileSchema,
} from './schemas';

describe('auth validation schemas', () => {
  it('validates loginSchema', () => {
    expect(loginSchema.safeParse({ email: 'user@example.com', password: 'secret' }).success).toBe(
      true,
    );
    expect(loginSchema.safeParse({ email: 'invalid', password: 'secret' }).success).toBe(false);
    expect(loginSchema.safeParse({ email: 'user@example.com', password: '' }).success).toBe(false);
  });

  it('validates registerSchema password match and length', () => {
    const valid = registerSchema.safeParse({
      display_name: 'Alice',
      email: 'alice@example.com',
      password: 'password123',
      confirm_password: 'password123',
    });
    expect(valid.success).toBe(true);

    const mismatch = registerSchema.safeParse({
      display_name: 'Alice',
      email: 'alice@example.com',
      password: 'password123',
      confirm_password: 'password999',
    });
    expect(mismatch.success).toBe(false);
    if (!mismatch.success) {
      expect(mismatch.error.issues[0]?.path).toContain('confirm_password');
    }
  });
});

describe('inventory and transaction schemas', () => {
  it('validates inventoryItemFormSchema required fields and YYYY-MM-DD dates', () => {
    const valid = inventoryItemFormSchema.safeParse({
      name: 'Whole Milk',
      category_id: 'cat-1',
      quantity: '2',
      unit: 'l',
      package_date: '2026-05-01',
      package_date_type: 'BEST_BEFORE',
    });
    expect(valid.success).toBe(true);
    if (valid.success) {
      expect(valid.data.quantity).toBe(2);
      expect(valid.data.storage_condition).toBe('UNKNOWN');
    }

    const badQty = inventoryItemFormSchema.safeParse({
      name: 'Milk',
      category_id: 'cat-1',
      quantity: 0,
      unit: 'l',
    });
    expect(badQty.success).toBe(false);

    const badDate = inventoryItemFormSchema.safeParse({
      name: 'Milk',
      category_id: 'cat-1',
      quantity: 1,
      unit: 'l',
      package_date: '05/01/2026',
    });
    expect(badDate.success).toBe(false);
  });

  it('enforces maxQuantity on consumption and waste schemas', () => {
    const consumeSchema = createConsumptionSchema(5);
    expect(consumeSchema.safeParse({ quantity: 5 }).success).toBe(true);
    expect(consumeSchema.safeParse({ quantity: 5.5 }).success).toBe(false);
    expect(consumeSchema.safeParse({ quantity: 0 }).success).toBe(false);

    const wasteSchema = createWasteSchema(3);
    expect(wasteSchema.safeParse({ quantity: 2, reason: 'EXPIRED' }).success).toBe(true);
    expect(wasteSchema.safeParse({ quantity: 4, reason: 'EXPIRED' }).success).toBe(false);
    expect(wasteSchema.safeParse({ quantity: 1, reason: 'INVALID_REASON' }).success).toBe(false);
  });

  it('validates adjustmentSchema rules for RESTOCKED vs ADJUSTED', () => {
    expect(
      adjustmentSchema.safeParse({ transaction_type: 'RESTOCKED', quantity_delta: 2 }).success,
    ).toBe(true);
    expect(
      adjustmentSchema.safeParse({ transaction_type: 'RESTOCKED', quantity_delta: -2 }).success,
    ).toBe(false);
    expect(
      adjustmentSchema.safeParse({ transaction_type: 'ADJUSTED', quantity_delta: -1.5 }).success,
    ).toBe(true);
    expect(
      adjustmentSchema.safeParse({ transaction_type: 'ADJUSTED', quantity_delta: 0 }).success,
    ).toBe(false);
  });
});

describe('household, profile, and notification preference schemas', () => {
  it('validates household, invitation, storage location, and profile schemas', () => {
    expect(
      createHouseholdSchema.safeParse({ name: 'Home Pantry', timezone: 'Asia/Jakarta' }).success,
    ).toBe(true);
    expect(createHouseholdSchema.safeParse({ name: '   ', timezone: 'UTC' }).success).toBe(false);

    expect(
      inviteMemberSchema.safeParse({ invited_email: 'bob@example.com', role: 'MEMBER' }).success,
    ).toBe(true);
    expect(inviteMemberSchema.safeParse({ invited_email: 'not-an-email' }).success).toBe(false);

    expect(
      storageLocationSchema.safeParse({ name: 'Top Fridge', storage_type: 'REFRIGERATOR' }).success,
    ).toBe(true);
    expect(
      storageLocationSchema.safeParse({ name: '', storage_type: 'REFRIGERATOR' }).success,
    ).toBe(false);

    expect(updateProfileSchema.safeParse({ display_name: 'Dewi' }).success).toBe(true);
    expect(updateProfileSchema.safeParse({ display_name: '' }).success).toBe(false);
  });

  it('validates notificationPreferencesSchema lead days and 24-hour quiet hours', () => {
    const valid = notificationPreferencesSchema.safeParse({
      in_app_enabled: true,
      push_enabled: false,
      expiry_attention_enabled: true,
      household_activity_enabled: true,
      scan_completed_enabled: true,
      reminder_lead_days: 3,
      quiet_hours_start: '22:00',
      quiet_hours_end: '07:30',
    });
    expect(valid.success).toBe(true);

    const invalidHours = notificationPreferencesSchema.safeParse({
      in_app_enabled: true,
      push_enabled: false,
      expiry_attention_enabled: true,
      household_activity_enabled: true,
      scan_completed_enabled: true,
      reminder_lead_days: 3,
      quiet_hours_start: '25:00',
      quiet_hours_end: '',
    });
    expect(invalidHours.success).toBe(false);

    const invalidLeadDays = notificationPreferencesSchema.safeParse({
      in_app_enabled: true,
      push_enabled: false,
      expiry_attention_enabled: true,
      household_activity_enabled: true,
      scan_completed_enabled: true,
      reminder_lead_days: 31,
    });
    expect(invalidLeadDays.success).toBe(false);
  });
});
