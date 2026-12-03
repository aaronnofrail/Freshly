import React from 'react';
import { act, render, screen, waitFor, within } from '@testing-library/react';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { Household } from '@/lib/api/types';
import { AppShell } from './AppShell';

const replaceMock = vi.fn();
const pushMock = vi.fn();
let mockPathname = '/dashboard';

const authState = {
  user: {
    id: 'user-1',
    email: 'dewi@example.com',
    display_name: 'Dewi',
    email_verified: true,
    status: 'ACTIVE' as const,
    created_at: '2026-01-01T00:00:00Z',
    updated_at: '2026-01-01T00:00:00Z',
  },
  isLoading: false,
  isAuthenticated: true,
  logout: vi.fn().mockResolvedValue(undefined),
};

const defaultHousehold: Household = {
  id: 'hh-1',
  name: 'Home Pantry',
  timezone: 'UTC',
  created_by: 'user-1',
  status: 'ACTIVE',
  my_role: 'OWNER',
  created_at: '2026-01-01T00:00:00Z',
  updated_at: '2026-01-01T00:00:00Z',
};

const householdState: {
  households: Household[];
  activeHousehold: Household | null;
  activeHouseholdId: string | null;
  isLoading: boolean;
  error: unknown;
  refetchHouseholds: ReturnType<typeof vi.fn>;
  switchHousehold: ReturnType<typeof vi.fn>;
} = {
  households: [defaultHousehold],
  activeHousehold: defaultHousehold,
  activeHouseholdId: 'hh-1',
  isLoading: false,
  error: null,
  refetchHouseholds: vi.fn(),
  switchHousehold: vi.fn(),
};

vi.mock('next/navigation', () => ({
  usePathname: () => mockPathname,
  useRouter: () => ({ replace: replaceMock, push: pushMock }),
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

vi.mock('./HouseholdSwitcher', () => ({
  HouseholdSwitcher: () => <div data-testid="household-switcher">Switcher</div>,
}));

vi.mock('@/lib/providers/AppProviders', () => ({
  useAuth: () => authState,
  useHousehold: () => householdState,
  useToast: () => ({ pushToast: vi.fn() }),
}));

vi.mock('@/lib/api/hooks', () => ({
  useCreateHousehold: () => ({ isPending: false, mutateAsync: vi.fn() }),
  useNotificationsList: () => ({
    data: {
      data: [],
      meta: { pagination: { total_items: 3 } },
    },
  }),
}));

describe('AppShell', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    mockPathname = '/dashboard';
    authState.isLoading = false;
    authState.isAuthenticated = true;
    householdState.households = [
      {
        id: 'hh-1',
        name: 'Home Pantry',
        timezone: 'UTC',
        created_by: 'user-1',
        status: 'ACTIVE',
        my_role: 'OWNER',
        created_at: '2026-01-01T00:00:00Z',
        updated_at: '2026-01-01T00:00:00Z',
      },
    ];
    householdState.activeHousehold = householdState.households[0] ?? null;
  });

  it('renders navigation links for authenticated routes and unread notification count', () => {
    render(
      <AppShell>
        <div>Dashboard Child</div>
      </AppShell>,
    );

    expect(screen.getByText('Dashboard Child')).toBeInTheDocument();
    expect(screen.getByRole('link', { name: /^Households$/i })).toHaveAttribute(
      'href',
      '/households',
    );
    expect(screen.getByRole('link', { name: /^Settings$/i })).toHaveAttribute('href', '/settings');
    expect(screen.getByLabelText(/Notifications \(3 unread\)/i)).toHaveAttribute(
      'href',
      '/notifications',
    );
  });

  it('renders the Botanical Bento atmospheric canvas, floating rounded desktop sidebar, and pill active nav styling', () => {
    const { container } = render(
      <AppShell>
        <div>Dashboard Child</div>
      </AppShell>,
    );

    const shellRoot = container.firstElementChild as HTMLElement;
    expect(shellRoot.className).toContain('bg-atmosphere');

    const desktopSidebar = container.querySelector('aside');
    expect(desktopSidebar).not.toBeNull();
    expect(desktopSidebar?.className).toContain('lg:rounded-card');

    const activeDashboardLink = screen.getByRole('link', { name: /^Dashboard$/i });
    expect(activeDashboardLink).toHaveAttribute('aria-current', 'page');
    expect(activeDashboardLink.className).toContain('rounded-full');
  });

  it('moves the app navbar down on downward scroll and brings it back on upward scroll', () => {
    render(
      <AppShell>
        <div>Dashboard Child</div>
      </AppShell>,
    );

    const header = screen.getByRole('banner');
    const scrollTo = (scrollY: number) => {
      Object.defineProperty(window, 'scrollY', {
        configurable: true,
        value: scrollY,
      });
      act(() => window.dispatchEvent(new Event('scroll')));
    };

    expect(header).toHaveClass('translate-y-0');
    expect(header).not.toHaveClass('translate-y-[100dvh]');
    expect(header.querySelector('[data-testid="app-header-bar"]')).toHaveClass(
      'bg-transparent',
    );
    expect(
      within(header).getByRole('link', { name: /Scan Food/i }),
    ).toHaveClass('bg-transparent');
    expect(
      within(header).getByRole('link', { name: /Add Item/i }),
    ).toHaveClass('bg-transparent');
    expect(
      within(header).getByRole('link', { name: /Notifications/i }),
    ).toHaveClass('bg-transparent');
    expect(
      within(header).getByRole('button', { name: /Open navigation menu/i }),
    ).toHaveClass('bg-transparent');

    [60, 62, 64, 66, 68, 70, 72].forEach(scrollTo);
    expect(header).toHaveClass('translate-y-[100dvh]');
    expect(header).toHaveAttribute('aria-hidden', 'true');

    [70, 68, 66, 64].forEach(scrollTo);
    expect(header).toHaveClass('translate-y-0');
    expect(header).toHaveAttribute('aria-hidden', 'false');

    scrollTo(0);
    expect(header).toHaveClass('translate-y-0');
    Object.defineProperty(window, 'scrollY', {
      configurable: true,
      value: 0,
    });
  });

  it('keeps the app navbar visible while it contains keyboard focus', () => {
    render(
      <AppShell>
        <div>Dashboard Child</div>
      </AppShell>,
    );

    const header = screen.getByRole('banner');
    screen.getByRole('link', { name: /Add Item/i }).focus();
    Object.defineProperty(window, 'scrollY', {
      configurable: true,
      value: 100,
    });
    act(() => window.dispatchEvent(new Event('scroll')));

    expect(header).toHaveClass('translate-y-0');
    expect(header).toHaveAttribute('aria-hidden', 'false');
    Object.defineProperty(window, 'scrollY', {
      configurable: true,
      value: 0,
    });
  });

  it('shows first-household onboarding fallback on /dashboard when user has zero households, but renders /households and /settings directly', () => {
    householdState.households = [];
    householdState.activeHousehold = null;

    const { rerender } = render(
      <AppShell>
        <div>Dashboard Child</div>
      </AppShell>,
    );

    expect(screen.getByText('Set Up Your First Household')).toBeInTheDocument();
    expect(screen.queryByText('Dashboard Child')).not.toBeInTheDocument();

    mockPathname = '/households';
    rerender(
      <AppShell>
        <div>Households Page Content</div>
      </AppShell>,
    );
    expect(screen.getByText('Households Page Content')).toBeInTheDocument();
  });

  it('redirects unauthenticated users to /login with next parameter', async () => {
    authState.isAuthenticated = false;
    mockPathname = '/notifications';

    render(
      <AppShell>
        <div>Secret</div>
      </AppShell>,
    );

    await waitFor(() => {
      expect(replaceMock).toHaveBeenCalledWith('/login?next=%2Fnotifications');
    });
  });
});
