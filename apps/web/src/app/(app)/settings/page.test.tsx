import React from 'react';
import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import SettingsPage from './page';

const replaceMock = vi.fn();
const pushToastMock = vi.fn();
const refreshUserMock = vi.fn().mockResolvedValue(undefined);
const logoutMock = vi.fn().mockResolvedValue(undefined);
const updateProfileMutate = vi.fn().mockResolvedValue({});
const updatePrefsMutate = vi.fn().mockResolvedValue({});
const authApiLogoutMock = vi.fn().mockResolvedValue(undefined);

vi.mock('next/navigation', () => ({
  useRouter: () => ({ replace: replaceMock }),
}));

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

vi.mock('@/lib/api/endpoints', () => ({
  authApi: {
    logout: (...args: unknown[]) => authApiLogoutMock(...args),
  },
}));

vi.mock('@/lib/providers/AppProviders', () => ({
  useAuth: () => ({
    user: {
      id: 'user-1',
      email: 'dewi@example.com',
      display_name: 'Dewi Puspitasari',
      email_verified: true,
      status: 'ACTIVE',
      created_at: '2026-01-01T00:00:00Z',
      updated_at: '2026-01-01T00:00:00Z',
    },
    refreshUser: refreshUserMock,
    logout: logoutMock,
  }),
  useHousehold: () => ({
    activeHousehold: {
      id: 'hh-1',
      name: 'Home Kitchen',
      timezone: 'Asia/Jakarta',
      my_role: 'OWNER',
      status: 'ACTIVE',
    },
  }),
  useToast: () => ({ pushToast: pushToastMock }),
}));

vi.mock('@/lib/api/hooks', () => ({
  useUpdateUserProfile: () => ({
    isPending: false,
    mutateAsync: updateProfileMutate,
  }),
  useNotificationPreferences: () => ({
    isLoading: false,
    error: null,
    refetch: vi.fn(),
    data: {
      data: {
        user_id: 'user-1',
        in_app_enabled: true,
        push_enabled: false,
        expiry_attention_enabled: true,
        household_activity_enabled: true,
        scan_completed_enabled: true,
        reminder_lead_days: 3,
        quiet_hours_start: '22:00',
        quiet_hours_end: '07:00',
        updated_at: '2026-05-01T00:00:00Z',
      },
    },
  }),
  useUpdateNotificationPreferences: () => ({
    isPending: false,
    mutateAsync: updatePrefsMutate,
  }),
}));

describe('SettingsPage', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('updates personal profile via PATCH /users/me and refreshes user context', async () => {
    const user = userEvent.setup();
    render(<SettingsPage />);

    const nameInput = screen.getByLabelText(/Display Name/i);
    expect(nameInput).toHaveValue('Dewi Puspitasari');

    await user.clear(nameInput);
    await user.type(nameInput, 'Dewi Updated');
    await user.click(screen.getByRole('button', { name: /save profile/i }));

    await waitFor(() => {
      expect(updateProfileMutate).toHaveBeenCalledWith({ display_name: 'Dewi Updated' });
    });
    expect(refreshUserMock).toHaveBeenCalledTimes(1);
  });

  it('saves notification preferences and links clearly to active household management', async () => {
    const user = userEvent.setup();
    render(<SettingsPage />);

    expect(screen.getByRole('link', { name: /manage active household/i })).toHaveAttribute(
      'href',
      '/households/hh-1',
    );

    const leadDaysInput = screen.getByLabelText(/Reminder Lead Days/i);
    await user.clear(leadDaysInput);
    await user.type(leadDaysInput, '5');
    await user.click(screen.getByRole('button', { name: /save notification preferences/i }));

    await waitFor(() => {
      expect(updatePrefsMutate).toHaveBeenCalledWith({
        in_app_enabled: true,
        push_enabled: false,
        expiry_attention_enabled: true,
        household_activity_enabled: true,
        scan_completed_enabled: true,
        reminder_lead_days: 5,
        quiet_hours_start: '22:00',
        quiet_hours_end: '07:00',
      });
    });
  });

  it('supports sign out and revoke all sessions controls', async () => {
    const user = userEvent.setup();
    render(<SettingsPage />);

    await user.click(screen.getByRole('button', { name: /^sign out$/i }));
    await waitFor(() => {
      expect(logoutMock).toHaveBeenCalledTimes(1);
      expect(replaceMock).toHaveBeenCalledWith('/login');
    });

    await user.click(screen.getByRole('button', { name: /sign out all devices/i }));
    await user.click(screen.getByRole('button', { name: /confirm sign out all/i }));
    await waitFor(() => {
      expect(authApiLogoutMock).toHaveBeenCalledWith({ revoke_all: true });
    });
  });
});
