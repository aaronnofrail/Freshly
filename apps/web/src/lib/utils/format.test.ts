import { describe, expect, it } from 'vitest';
import {
  DATE_BASIS_LABELS,
  NOTIFICATION_TYPE_LABELS,
  PACKAGE_DATE_TYPE_LABELS,
  PRIORITY_LABELS,
  STORAGE_LOCATION_TYPE_LABELS,
  formatDateOnly,
  formatDateTime,
} from './format';

describe('formatDateOnly', () => {
  it('returns "Not set" for empty values', () => {
    expect(formatDateOnly(null)).toBe('Not set');
    expect(formatDateOnly(undefined)).toBe('Not set');
    expect(formatDateOnly('')).toBe('Not set');
  });

  it('formats YYYY-MM-DD deterministically in UTC without off-by-one shift', () => {
    expect(formatDateOnly('2026-03-15')).toBe('Mar 15, 2026');
    expect(formatDateOnly(' 2026-12-01 ')).toBe('Dec 1, 2026');
  });

  it('falls back to formatDateTime for ISO timestamps', () => {
    const formatted = formatDateOnly('2026-03-15T10:30:00Z');
    expect(formatted).toContain('2026');
    expect(formatted).toContain('Mar');
  });
});

describe('formatDateTime', () => {
  it('returns "Not available" for empty values', () => {
    expect(formatDateTime(null)).toBe('Not available');
    expect(formatDateTime(undefined)).toBe('Not available');
  });

  it('returns raw string if date is invalid', () => {
    expect(formatDateTime('not-a-date')).toBe('not-a-date');
  });

  it('formats valid ISO timestamp with optional timezone', () => {
    const formatted = formatDateTime('2026-06-01T14:15:00Z', 'UTC');
    expect(formatted).toContain('Jun 1, 2026');
  });
});

describe('label maps', () => {
  it('contains expected domain labels', () => {
    expect(PRIORITY_LABELS.URGENT_ATTENTION).toBe('Urgent Attention');
    expect(PRIORITY_LABELS.UNKNOWN).toBe('Unknown');
    expect(PACKAGE_DATE_TYPE_LABELS.BEST_BEFORE).toBe('Best Before');
    expect(DATE_BASIS_LABELS.ESTIMATED_SHELF_LIFE).toBe('Estimated Shelf-Life Rule');
    expect(NOTIFICATION_TYPE_LABELS.HOUSEHOLD_INVITATION).toBe('Household Invitation');
    expect(STORAGE_LOCATION_TYPE_LABELS.FREEZER).toBe('Freezer');
  });
});
