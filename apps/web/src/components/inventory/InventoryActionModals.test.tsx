import React from 'react';
import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { InventoryItem } from '@/lib/api/types';
import { AdjustStockModal, ConsumeModal, WasteModal, toActionTarget } from './InventoryActionModals';

const pushToastMock = vi.fn();
const consumeMutateAsync = vi.fn();
const wasteMutateAsync = vi.fn();
const adjustMutateAsync = vi.fn();

vi.mock('@/lib/providers/AppProviders', () => ({
  useToast: () => ({ pushToast: pushToastMock }),
}));

vi.mock('@/lib/api/hooks', () => ({
  useRecordConsumption: () => ({
    isPending: false,
    mutateAsync: consumeMutateAsync,
  }),
  useRecordWaste: () => ({
    isPending: false,
    mutateAsync: wasteMutateAsync,
  }),
  useAdjustStock: () => ({
    isPending: false,
    mutateAsync: adjustMutateAsync,
  }),
}));

const sampleItem: InventoryItem = {
  id: 'item-1',
  household_id: 'hh-1',
  name: 'Apples',
  category_id: 'cat-1',
  quantity: 4,
  unit: 'pcs',
  package_date_type: 'UNKNOWN',
  status: 'ACTIVE',
  priority: 'NORMAL',
  version: 3,
  created_by: 'user-1',
  created_at: '2026-05-01T00:00:00Z',
  updated_at: '2026-05-01T00:00:00Z',
};

describe('InventoryActionModals', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    consumeMutateAsync.mockResolvedValue({});
    wasteMutateAsync.mockResolvedValue({});
    adjustMutateAsync.mockResolvedValue({});
  });

  it('ConsumeModal enforces available stock and submits consumption with expected_version', async () => {
    const user = userEvent.setup();
    const onClose = vi.fn();
    const onSuccess = vi.fn();

    render(
      <ConsumeModal
        item={toActionTarget(sampleItem)}
        isOpen
        onClose={onClose}
        onSuccess={onSuccess}
      />,
    );

    const qtyInput = screen.getByLabelText(/Quantity consumed/i);
    await user.clear(qtyInput);
    await user.type(qtyInput, '10');
    await user.click(screen.getByRole('button', { name: /confirm consumption/i }));
    expect(await screen.findByText(/Cannot exceed available quantity \(4\)/i)).toBeInTheDocument();
    expect(consumeMutateAsync).not.toHaveBeenCalled();

    await user.click(screen.getByRole('button', { name: /use half \(2 pcs\)/i }));
    await user.click(screen.getByRole('button', { name: /confirm consumption/i }));

    await waitFor(() => {
      expect(consumeMutateAsync).toHaveBeenCalledWith({
        itemId: 'item-1',
        payload: {
          quantity: 2,
          unit: 'pcs',
          notes: null,
          expected_version: 3,
        },
      });
    });
    expect(onSuccess).toHaveBeenCalled();
    expect(onClose).toHaveBeenCalled();
  });

  it('WasteModal submits waste reason and quantity', async () => {
    const user = userEvent.setup();
    const onClose = vi.fn();

    render(<WasteModal item={toActionTarget(sampleItem)} isOpen onClose={onClose} />);

    await user.selectOptions(screen.getByLabelText(/Reason/i), 'DAMAGED');
    await user.click(screen.getByRole('button', { name: /confirm discard/i }));

    await waitFor(() => {
      expect(wasteMutateAsync).toHaveBeenCalledWith({
        itemId: 'item-1',
        payload: {
          quantity: 4,
          unit: 'pcs',
          reason: 'DAMAGED',
          notes: null,
          expected_version: 3,
        },
      });
    });
    expect(onClose).toHaveBeenCalled();
  });

  it('AdjustStockModal validates RESTOCKED positive delta and allows negative ADJUSTED delta', async () => {
    const user = userEvent.setup();
    const onClose = vi.fn();

    render(<AdjustStockModal item={sampleItem} isOpen onClose={onClose} />);

    const deltaInput = screen.getByLabelText(/Quantity change/i);
    await user.clear(deltaInput);
    await user.type(deltaInput, '-2');
    await user.click(screen.getByRole('button', { name: /apply stock change/i }));
    expect(await screen.findByText(/Restock quantity must be positive/i)).toBeInTheDocument();
    expect(adjustMutateAsync).not.toHaveBeenCalled();

    await user.selectOptions(screen.getByLabelText(/Adjustment Type/i), 'ADJUSTED');
    await user.click(screen.getByRole('button', { name: /apply stock change/i }));

    await waitFor(() => {
      expect(adjustMutateAsync).toHaveBeenCalledWith({
        itemId: 'item-1',
        payload: {
          transaction_type: 'ADJUSTED',
          quantity_delta: -2,
          unit: 'pcs',
          reason: null,
          notes: null,
          expected_version: 3,
        },
      });
    });
    expect(onClose).toHaveBeenCalled();
  });
});
