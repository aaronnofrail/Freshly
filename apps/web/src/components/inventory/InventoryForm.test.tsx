import React from 'react';
import { screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { InventoryItem } from '@/lib/api/types';
import { renderWithQueryClient } from '@/test/test-utils';
import { InventoryForm } from './InventoryForm';

const pushToastMock = vi.fn();
const createStorageMutateAsync = vi.fn();

vi.mock('@/lib/providers/AppProviders', () => ({
  useToast: () => ({ pushToast: pushToastMock }),
}));

vi.mock('@/lib/api/hooks', () => ({
  useFoodCategories: () => ({
    isLoading: false,
    error: null,
    refetch: vi.fn(),
    data: {
      data: [
        { id: 'cat-dairy', slug: 'dairy', name: 'Dairy' },
        { id: 'cat-produce', slug: 'produce', name: 'Produce' },
      ],
    },
  }),
  useMeasurementUnits: () => ({
    isLoading: false,
    error: null,
    refetch: vi.fn(),
    data: {
      data: [
        { code: 'l', name: 'Liter', dimension: 'VOLUME' },
        { code: 'kg', name: 'Kilogram', dimension: 'MASS' },
      ],
    },
  }),
  useStorageLocations: () => ({
    isLoading: false,
    error: null,
    refetch: vi.fn(),
    data: {
      data: [
        {
          id: 'loc-1',
          household_id: 'hh-1',
          name: 'Kitchen Fridge',
          storage_type: 'REFRIGERATOR',
          created_at: '2026-01-01T00:00:00Z',
          updated_at: '2026-01-01T00:00:00Z',
        },
      ],
    },
  }),
  useFoodProducts: (search?: string, enabled?: boolean) => ({
    isLoading: false,
    data: {
      data:
        enabled && search?.toLowerCase().includes('milk')
          ? [
              {
                id: 'prod-milk',
                category_id: 'cat-dairy',
                name: 'Organic Whole Milk',
                brand: 'Green Farm',
                default_unit_code: 'l',
                status: 'ACTIVE',
              },
            ]
          : [],
    },
  }),
  useCreateStorageLocation: () => ({
    isPending: false,
    mutateAsync: createStorageMutateAsync,
  }),
}));

describe('InventoryForm', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('validates required fields and submits create payload including catalog quick-match', async () => {
    const user = userEvent.setup();
    const onSubmitCreate = vi.fn().mockResolvedValue(undefined);

    renderWithQueryClient(
      <InventoryForm householdId="hh-1" mode="create" onSubmitCreate={onSubmitCreate} />,
    );

    // Submit empty food name -> validation error
    await user.click(screen.getByRole('button', { name: /save food item/i }));
    expect(await screen.findByText('Food name is required.')).toBeInTheDocument();
    expect(onSubmitCreate).not.toHaveBeenCalled();

    // Quick match from catalog
    await user.type(screen.getByLabelText(/Quick Match from Food Catalog/i), 'milk');
    const suggestionBtn = await screen.findByRole('button', { name: /Organic Whole Milk/i });
    await user.click(suggestionBtn);

    expect(screen.getByLabelText(/Food Name/i)).toHaveValue('Organic Whole Milk');

    await user.selectOptions(screen.getByLabelText(/Storage Location/i), 'loc-1');
    await user.selectOptions(screen.getByLabelText(/Storage Condition/i), 'REFRIGERATED');

    await user.click(screen.getByRole('button', { name: /save food item/i }));

    await waitFor(() => {
      expect(onSubmitCreate).toHaveBeenCalledTimes(1);
    });
    expect(onSubmitCreate).toHaveBeenCalledWith(
      expect.objectContaining({
        name: 'Organic Whole Milk',
        category_id: 'cat-dairy',
        quantity: 1,
        unit: 'l',
        storage_location_id: 'loc-1',
        storage_condition: 'REFRIGERATED',
        food_product_id: 'prod-milk',
      }),
    );
  });

  it('pre-fills fields in edit mode and submits expected_version without quantity/unit', async () => {
    const user = userEvent.setup();
    const onSubmitEdit = vi.fn().mockResolvedValue(undefined);
    const initialItem: InventoryItem = {
      id: 'item-1',
      household_id: 'hh-1',
      name: 'Spinach',
      category_id: 'cat-produce',
      quantity: 200,
      unit: 'g',
      storage_condition: 'REFRIGERATED',
      package_date: '2026-05-05',
      package_date_type: 'PACKED_ON',
      status: 'ACTIVE',
      priority: 'NORMAL',
      version: 4,
      created_by: 'user-1',
      created_at: '2026-05-01T00:00:00Z',
      updated_at: '2026-05-01T00:00:00Z',
    };

    renderWithQueryClient(
      <InventoryForm
        householdId="hh-1"
        mode="edit"
        initialItem={initialItem}
        onSubmitEdit={onSubmitEdit}
      />,
    );

    expect(screen.queryByLabelText(/^Quantity/i)).not.toBeInTheDocument();
    const nameInput = screen.getByLabelText(/Food Name/i);
    await user.clear(nameInput);
    await user.type(nameInput, 'Baby Spinach');
    await user.click(screen.getByRole('button', { name: /save changes/i }));

    await waitFor(() => {
      expect(onSubmitEdit).toHaveBeenCalledTimes(1);
    });
    expect(onSubmitEdit).toHaveBeenCalledWith(
      expect.objectContaining({
        expected_version: 4,
        name: 'Baby Spinach',
        category_id: 'cat-produce',
        package_date: '2026-05-05',
        package_date_type: 'PACKED_ON',
      }),
    );
  });
});
