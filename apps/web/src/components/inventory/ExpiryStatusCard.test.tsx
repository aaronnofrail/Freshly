import React from 'react';
import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import type { InventoryItem } from '@/lib/api/types';
import { ExpiryStatusCard } from './ExpiryStatusCard';

function makeItem(overrides: Partial<InventoryItem> = {}): InventoryItem {
  return {
    id: 'item-1',
    household_id: 'hh-1',
    name: 'Whole Milk',
    category_id: 'cat-dairy',
    category_name: 'Dairy',
    quantity: 1,
    unit: 'l',
    package_date: '2026-05-10',
    package_date_type: 'BEST_BEFORE',
    estimated_shelf_life_end: '2026-05-12',
    status: 'ACTIVE',
    priority: 'CONSUME_SOON',
    version: 1,
    created_by: 'user-1',
    created_at: '2026-05-01T00:00:00Z',
    updated_at: '2026-05-01T00:00:00Z',
    latest_evaluation: {
      id: 'eval-1',
      household_id: 'hh-1',
      inventory_item_id: 'item-1',
      evaluation_status: 'COMPLETED',
      priority: 'CONSUME_SOON',
      date_basis: 'PACKAGE_DATE',
      evaluated_date: '2026-05-10',
      explanation: 'Best-before date is within 3 days under refrigerated storage.',
      missing_information: [],
      rule_reference: 'DAIRY_REFRIGERATED_V1',
      rule_version: '1.0',
      evaluated_at: '2026-05-08T08:00:00Z',
    },
    ...overrides,
  };
}

describe('ExpiryStatusCard', () => {
  it('displays explainable evaluation, separates package date from shelf-life estimate, and shows safety disclaimer', () => {
    const item = makeItem();
    render(<ExpiryStatusCard item={item} />);

    expect(screen.getByText('Consume Soon')).toBeInTheDocument();
    expect(
      screen.getByText('Best-before date is within 3 days under refrigerated storage.'),
    ).toBeInTheDocument();
    expect(screen.getAllByText('Printed Package Date').length).toBeGreaterThanOrEqual(1);
    expect(screen.getByText('Estimated Shelf-Life End')).toBeInTheDocument();
    expect(screen.getAllByText('May 10, 2026').length).toBeGreaterThanOrEqual(1);
    expect(screen.getByText('May 12, 2026')).toBeInTheDocument();
    expect(screen.getByText(/Type: Best Before/i)).toBeInTheDocument();
    expect(screen.getByText(/Rule reference: DAIRY_REFRIGERATED_V1/i)).toBeInTheDocument();
    expect(screen.getByText(/not food safety certifications/i)).toBeInTheDocument();
  });

  it('renders explicit UNKNOWN guidance and missing information without assuming Normal', () => {
    const item = makeItem({
      priority: 'UNKNOWN',
      package_date: null,
      package_date_type: 'UNKNOWN',
      estimated_shelf_life_end: null,
      latest_evaluation: {
        id: 'eval-2',
        household_id: 'hh-1',
        inventory_item_id: 'item-1',
        evaluation_status: 'UNKNOWN',
        priority: 'UNKNOWN',
        date_basis: 'NONE',
        evaluated_date: null,
        explanation: 'Cannot compute priority without package date or storage condition.',
        missing_information: ['Printed package date is missing', 'Storage condition is Unknown'],
        evaluated_at: '2026-05-08T08:00:00Z',
      },
    });

    render(<ExpiryStatusCard item={item} />);

    expect(screen.getByText('Unknown')).toBeInTheDocument();
    expect(
      screen.getByText(/Priority is UNKNOWN — missing or incomplete evidence/i),
    ).toBeInTheDocument();
    expect(
      screen.getByText(/Freshly never assumes an item with missing or conflicting information is Normal/i),
    ).toBeInTheDocument();
    expect(screen.getByText('Printed package date is missing')).toBeInTheDocument();
    expect(screen.getByText('Storage condition is Unknown')).toBeInTheDocument();
    expect(screen.getByText('Not recorded')).toBeInTheDocument();
    expect(screen.getByText('Not available')).toBeInTheDocument();
  });

  it('calls onReevaluate when Re-evaluate button is clicked', async () => {
    const user = userEvent.setup();
    const onReevaluate = vi.fn();
    render(<ExpiryStatusCard item={makeItem()} onReevaluate={onReevaluate} />);

    await user.click(screen.getByRole('button', { name: /re-evaluate/i }));
    expect(onReevaluate).toHaveBeenCalledTimes(1);
  });
});
