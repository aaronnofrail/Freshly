import React from 'react';
import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import NotificationsPage from './page';

const pushToastMock = vi.fn();
const markReadMutate = vi.fn().mockResolvedValue({});
const markAllReadMutate = vi.fn().mockResolvedValue({ data: { updated_count: 1 } });
const refetchMock = vi.fn();

let mockListState: {
  isLoading: boolean;
  error: unknown;
  data?: {
    data: Array<{
      id: string;
      user_id: string;
      household_id?: string | null;
      notification_type:
        | 'INVENTORY_ATTENTION'
        | 'HOUSEHOLD_INVITATION'
        | 'SCAN_COMPLETED';
      title: string;
      message: string;
      reference_type?: string | null;
      reference_id?: string | null;
      read_at?: string | null;
      created_at: string;
    }>;
    meta?: {
      pagination?: {
        page: number;
        limit: number;
        total_items: number;
        total_pages: number;
        has_next: boolean;
        has_prev: boolean;
      };
    };
  };
};

vi.mock('next/link', () => ({
  default: ({
    href,
    children,
    ...props
  }: React.AnchorHTMLAttributes<HTMLAnchorElement> & { href: string }) => (
    <a href={href} {...props}>
      {children}
    </a>
  ),
}));

vi.mock('@/lib/providers/AppProviders', () => ({
  useHousehold: () => ({
    activeHousehold: { id: 'hh-1', name: 'Home Pantry' },
    activeHouseholdId: 'hh-1',
  }),
  useToast: () => ({ pushToast: pushToastMock }),
}));

vi.mock('@/lib/api/hooks', () => ({
  useNotificationsList: () => ({
    ...mockListState,
    refetch: refetchMock,
  }),
  useMarkNotificationRead: () => ({
    isPending: false,
    mutateAsync: markReadMutate,
  }),
  useMarkAllNotificationsRead: () => ({
    isPending: false,
    mutateAsync: markAllReadMutate,
  }),
}));

describe('NotificationsPage', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    mockListState = {
      isLoading: false,
      error: null,
      data: {
        data: [
          {
            id: 'notif-1',
            user_id: 'user-1',
            household_id: 'hh-1',
            notification_type: 'INVENTORY_ATTENTION',
            title: 'Milk requires attention',
            message: 'Best before date is tomorrow.',
            reference_type: 'inventory_item',
            reference_id: 'item-1',
            read_at: null,
            created_at: '2026-05-01T10:00:00Z',
          },
          {
            id: 'notif-2',
            user_id: 'user-1',
            household_id: 'hh-1',
            notification_type: 'SCAN_COMPLETED',
            title: 'Scan ready for review',
            message: 'Review candidate details before saving.',
            reference_type: 'scan_session',
            reference_id: 'scan-9',
            read_at: '2026-05-01T11:00:00Z',
            created_at: '2026-05-01T09:00:00Z',
          },
        ],
        meta: {
          pagination: {
            page: 1,
            limit: 20,
            total_items: 2,
            total_pages: 1,
            has_next: false,
            has_prev: false,
          },
        },
      },
    };
  });

  it('renders loading, empty, and error states cleanly', async () => {
    const user = userEvent.setup();
    mockListState = { isLoading: true, error: null };
    const { rerender } = render(<NotificationsPage />);
    expect(screen.getByRole('status', { name: /loading notifications/i })).toBeInTheDocument();

    mockListState = { isLoading: false, error: new Error('Network down') };
    rerender(<NotificationsPage />);
    expect(screen.getByText('Unable to load notifications')).toBeInTheDocument();
    await user.click(screen.getByRole('button', { name: /retry/i }));
    expect(refetchMock).toHaveBeenCalledTimes(1);

    mockListState = { isLoading: false, error: null, data: { data: [] } };
    rerender(<NotificationsPage />);
    expect(screen.getByText('No notifications yet')).toBeInTheDocument();
  });

  it('renders notifications with deep links and supports mark read and mark all read', async () => {
    const user = userEvent.setup();
    render(<NotificationsPage />);

    expect(screen.getByText('Milk requires attention')).toBeInTheDocument();
    expect(screen.getByText('Unread')).toBeInTheDocument();
    expect(screen.getByRole('link', { name: /open item/i })).toHaveAttribute(
      'href',
      '/inventory/item-1',
    );
    expect(screen.getByRole('link', { name: /open scan/i })).toHaveAttribute(
      'href',
      '/scans/scan-9',
    );

    await user.click(screen.getByRole('button', { name: /mark as read/i }));
    await waitFor(() => {
      expect(markReadMutate).toHaveBeenCalledWith('notif-1');
    });

    await user.click(screen.getByRole('button', { name: /mark all read/i }));
    await waitFor(() => {
      expect(markAllReadMutate).toHaveBeenCalledWith(undefined);
    });
  });
});
