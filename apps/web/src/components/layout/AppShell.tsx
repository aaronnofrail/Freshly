'use client';

import React, { useEffect, useRef, useState } from 'react';
import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import {
  BarChart3,
  Bell,
  CalendarCheck2,
  Camera,
  Home,
  LayoutDashboard,
  Leaf,
  LogOut,
  Menu,
  Package,
  Plus,
  Settings,
  Users,
  X,
} from 'lucide-react';
import { useAuth, useHousehold, useToast } from '@/lib/providers/AppProviders';
import { useCreateHousehold, useNotificationsList } from '@/lib/api/hooks';
import { getErrorMessage } from '@/lib/api/errors';
import { HouseholdSwitcher } from './HouseholdSwitcher';
import { Button } from '@/components/ui/Button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/Card';
import { FormField, Input } from '@/components/ui/Field';
import { ErrorState, LoadingSkeleton } from '@/components/ui/StateFeedback';

interface NavItem {
  href: string;
  label: string;
  Icon: React.ComponentType<{ className?: string; 'aria-hidden'?: boolean }>;
  matchPrefix?: boolean;
}

const PRIMARY_NAV: NavItem[] = [
  { href: '/dashboard', label: 'Dashboard', Icon: LayoutDashboard },
  { href: '/inventory', label: 'Inventory', Icon: Package, matchPrefix: true },
  { href: '/scans', label: 'Scan Food', Icon: Camera, matchPrefix: true },
  { href: '/planner', label: 'Planner', Icon: CalendarCheck2 },
  { href: '/analytics', label: 'Analytics', Icon: BarChart3 },
];

const SECONDARY_NAV: NavItem[] = [
  { href: '/notifications', label: 'Notifications', Icon: Bell },
  { href: '/households', label: 'Households', Icon: Users, matchPrefix: true },
  { href: '/settings', label: 'Settings', Icon: Settings },
];

function isNavActive(pathname: string, item: NavItem): boolean {
  if (pathname === item.href) return true;
  if (item.matchPrefix && pathname.startsWith(`${item.href}/`)) return true;
  return false;
}

export function AppShell({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  const router = useRouter();
  const { user, isLoading: authLoading, isAuthenticated, logout } = useAuth();
  const {
    households,
    activeHousehold,
    isLoading: householdsLoading,
    error: householdsError,
    refetchHouseholds,
    switchHousehold,
  } = useHousehold();
  const { pushToast } = useToast();

  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const closeButtonRef = useRef<HTMLButtonElement>(null);
  const headerRef = useRef<HTMLElement>(null);
  const [headerVisible, setHeaderVisible] = useState(true);
  const createHousehold = useCreateHousehold();
  const [newHouseholdName, setNewHouseholdName] = useState('');
  const [joinToken, setJoinToken] = useState('');

  const unreadQuery = useNotificationsList({ unread_only: true, limit: 1 });
  const unreadCount = unreadQuery.data?.meta?.pagination?.total_items ?? unreadQuery.data?.data?.length ?? 0;

  useEffect(() => {
    if (!authLoading && !isAuthenticated) {
      const target = pathname ? `?next=${encodeURIComponent(pathname)}` : '';
      router.replace(`/login${target}`);
    }
  }, [authLoading, isAuthenticated, pathname, router]);

  useEffect(() => {
    setMobileMenuOpen(false);
  }, [pathname]);

  useEffect(() => {
    let previousScrollY = window.scrollY;
    let scrollDirection = 0;
    let directionStartY = previousScrollY;

    const handleScroll = () => {
      const currentScrollY = window.scrollY;
      const scrollDelta = currentScrollY - previousScrollY;
      const headerHasFocus =
        headerRef.current?.contains(document.activeElement) ?? false;

      if (mobileMenuOpen || currentScrollY <= 16 || headerHasFocus) {
        setHeaderVisible(true);
        scrollDirection = 0;
        directionStartY = currentScrollY;
      } else if (scrollDelta !== 0) {
        const nextDirection = Math.sign(scrollDelta);
        if (nextDirection !== scrollDirection) {
          scrollDirection = nextDirection;
          directionStartY = previousScrollY;
        }

        if (Math.abs(currentScrollY - directionStartY) >= 8) {
          if (scrollDirection > 0 && currentScrollY > 64) {
            setHeaderVisible(false);
          } else if (scrollDirection < 0) {
            setHeaderVisible(true);
          }
        }
      }

      previousScrollY = currentScrollY;
    };

    window.addEventListener('scroll', handleScroll, { passive: true });
    return () => window.removeEventListener('scroll', handleScroll);
  }, [mobileMenuOpen]);

  useEffect(() => {
    if (!mobileMenuOpen) return;
    closeButtonRef.current?.focus();
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        setMobileMenuOpen(false);
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [mobileMenuOpen]);

  const handleLogout = async () => {
    await logout();
    router.replace('/login');
  };

  if (authLoading) {
    return (
      <div className="min-h-screen bg-atmosphere text-text-primary">
        <div className="mx-auto max-w-5xl px-4 py-12">
          <LoadingSkeleton rows={4} label="Loading your Freshly workspace" />
        </div>
      </div>
    );
  }

  if (!isAuthenticated) {
    return (
      <div className="min-h-screen bg-atmosphere text-text-primary">
        <div className="mx-auto max-w-xl px-4 py-12">
          <LoadingSkeleton rows={2} label="Redirecting to login" />
        </div>
      </div>
    );
  }

  const renderNavLinks = (onNavigate?: () => void) => (
    <nav aria-label="Main navigation" className="flex flex-1 flex-col justify-between gap-6">
      <div className="space-y-6">
        <div>
          <p className="px-3 font-mono text-[11px] font-semibold uppercase tracking-[0.09em] text-text-secondary">
            Workspace
          </p>
          <ul className="mt-2 space-y-1">
            {PRIMARY_NAV.map((item) => {
              const active = isNavActive(pathname, item);
              const { Icon } = item;
              return (
                <li key={item.href}>
                  <Link
                    href={item.href}
                    onClick={onNavigate}
                    aria-current={active ? 'page' : undefined}
                    className={`flex items-center gap-3 rounded-full px-3.5 py-2 text-sm font-medium transition-colors ${
                      active
                        ? 'bg-primary text-white shadow-card'
                        : 'text-text-primary hover:bg-background/80'
                    }`}
                  >
                    <Icon className="h-4 w-4 shrink-0" aria-hidden={true} />
                    <span>{item.label}</span>
                  </Link>
                </li>
              );
            })}
          </ul>
        </div>

        <div>
          <p className="px-3 font-mono text-[11px] font-semibold uppercase tracking-[0.09em] text-text-secondary">
            Household & Account
          </p>
          <ul className="mt-2 space-y-1">
            {SECONDARY_NAV.map((item) => {
              const active = isNavActive(pathname, item);
              const { Icon } = item;
              const isNotif = item.href === '/notifications';
              return (
                <li key={item.href}>
                  <Link
                    href={item.href}
                    onClick={onNavigate}
                    aria-current={active ? 'page' : undefined}
                    className={`flex items-center justify-between gap-3 rounded-full px-3.5 py-2 text-sm font-medium transition-colors ${
                      active
                        ? 'bg-primary text-white shadow-card'
                        : 'text-text-primary hover:bg-background/80'
                    }`}
                  >
                    <span className="flex items-center gap-3">
                      <Icon className="h-4 w-4 shrink-0" aria-hidden={true} />
                      <span>{item.label}</span>
                    </span>
                    {isNotif && unreadCount > 0 ? (
                      <span
                        className={`rounded-full px-2 py-0.5 font-mono text-[11px] font-semibold ${
                          active ? 'bg-white text-primary' : 'bg-accent text-ink'
                        }`}
                      >
                        {unreadCount > 99 ? '99+' : unreadCount}
                      </span>
                    ) : null}
                  </Link>
                </li>
              );
            })}
          </ul>
        </div>
      </div>

      <div className="border-t border-border/80 pt-4">
        <div className="mb-3 px-3">
          <p className="truncate text-sm font-semibold text-text-primary">
            {user?.display_name ?? 'Freshly User'}
          </p>
          <p className="truncate text-xs text-text-secondary">{user?.email}</p>
        </div>
        <Button
          variant="ghost"
          size="sm"
          onClick={handleLogout}
          className="w-full justify-start text-text-secondary hover:text-error"
        >
          <LogOut className="h-4 w-4" aria-hidden="true" />
          <span>Sign out</span>
        </Button>
      </div>
    </nav>
  );

  const handleFirstHouseholdCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = newHouseholdName.trim();
    if (!trimmed) return;
    try {
      const tz =
        typeof Intl !== 'undefined'
          ? Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC'
          : 'UTC';
      const created = await createHousehold.mutateAsync({ name: trimmed, timezone: tz });
      switchHousehold(created.data.id);
      setNewHouseholdName('');
      pushToast({
        title: 'Household ready',
        description: `Created "${created.data.name}". You can now track inventory.`,
        variant: 'success',
      });
    } catch (err) {
      pushToast({
        title: 'Failed to create household',
        description: getErrorMessage(err),
        variant: 'error',
      });
    }
  };

  const handleFirstJoin = (e: React.FormEvent) => {
    e.preventDefault();
    const cleaned = joinToken.trim();
    if (!cleaned) return;
    const tokenMatch = /\/invitations\/([^/?#]+)/.exec(cleaned);
    const extracted = tokenMatch?.[1] ?? cleaned;
    router.push(`/invitations/${encodeURIComponent(extracted)}`);
  };

  const showOnboardingFallback =
    !householdsLoading &&
    !householdsError &&
    households.length === 0 &&
    !pathname.startsWith('/households') &&
    !pathname.startsWith('/settings');

  return (
    <div className="min-h-screen bg-atmosphere text-text-primary">
      {/* Desktop Floating Rounded Sidebar */}
      <aside className="hidden lg:fixed lg:inset-y-4 lg:left-4 lg:z-30 lg:flex lg:w-64 lg:flex-col lg:rounded-card lg:border lg:border-white/70 lg:bg-white/85 lg:shadow-card lg:backdrop-blur-xl">
        <div className="flex h-16 items-center gap-2.5 border-b border-border/70 px-5">
          <Link href="/dashboard" className="flex items-center gap-2.5">
            <span className="flex h-8 w-8 items-center justify-center rounded-full bg-primary text-white">
              <Leaf className="h-4 w-4" aria-hidden="true" />
            </span>
            <div>
              <span className="font-display text-base font-bold tracking-tight text-ink">
                freshly.
              </span>
              <span className="block font-mono text-[10px] font-medium uppercase tracking-[0.08em] text-text-secondary">
                Botanical Pantry
              </span>
            </div>
          </Link>
        </div>
        <div className="flex flex-1 flex-col overflow-y-auto p-4">{renderNavLinks()}</div>
      </aside>

      {/* Mobile Navigation Drawer */}
      {mobileMenuOpen ? (
        <div className="fixed inset-0 z-50 lg:hidden" role="presentation">
          <div
            className="fixed inset-0 bg-ink/45 backdrop-blur-sm"
            onClick={() => setMobileMenuOpen(false)}
          />
          <div
            id="mobile-nav-drawer"
            role="dialog"
            aria-modal="true"
            aria-label="Navigation menu"
            className="fixed inset-y-2 left-2 flex w-72 max-w-[85vw] flex-col rounded-card border border-white/70 bg-white/95 shadow-popover backdrop-blur-xl"
          >
            <div className="flex h-16 items-center justify-between border-b border-border/70 px-4">
              <Link
                href="/dashboard"
                onClick={() => setMobileMenuOpen(false)}
                className="flex items-center gap-2"
              >
                <span className="flex h-8 w-8 items-center justify-center rounded-full bg-primary text-white">
                  <Leaf className="h-4 w-4" aria-hidden="true" />
                </span>
                <span className="font-display text-base font-bold text-ink">freshly.</span>
              </Link>
              <button
                ref={closeButtonRef}
                type="button"
                onClick={() => setMobileMenuOpen(false)}
                aria-label="Close navigation menu"
                className="rounded-full p-1.5 text-text-secondary hover:bg-background hover:text-text-primary"
              >
                <X className="h-5 w-5" aria-hidden="true" />
              </button>
            </div>
            <div className="flex flex-1 flex-col overflow-y-auto p-4">
              {renderNavLinks(() => setMobileMenuOpen(false))}
            </div>
          </div>
        </div>
      ) : null}

      {/* Main Content Area */}
      <div className="flex min-h-screen flex-col lg:pl-72">
        <header
          ref={headerRef}
          aria-hidden={!headerVisible}
          inert={!headerVisible}
          className={`sticky top-0 z-20 px-4 pt-3 transition-transform duration-300 motion-reduce:transition-none sm:px-6 lg:px-8 ${
            headerVisible ? 'translate-y-0' : 'translate-y-[100dvh]'
          }`}
        >
          <div
            data-testid="app-header-bar"
            className="mx-auto flex h-14 max-w-7xl items-center justify-between gap-3 rounded-full border border-transparent bg-transparent px-4 shadow-none backdrop-blur-none"
          >
            <div className="flex items-center gap-2.5">
              <button
                type="button"
                onClick={() => setMobileMenuOpen(true)}
                aria-expanded={mobileMenuOpen}
                aria-controls="mobile-nav-drawer"
                aria-label="Open navigation menu"
                className="rounded-full border border-transparent bg-transparent p-2 text-text-primary hover:bg-white/30 lg:hidden"
              >
                <Menu className="h-4 w-4" aria-hidden="true" />
              </button>
              <HouseholdSwitcher />
            </div>

            <div className="flex items-center gap-2">
              <Link
                href="/scans"
                className="hidden items-center gap-1.5 rounded-full border border-transparent bg-transparent px-3.5 py-1.5 text-sm font-medium text-text-primary transition-colors hover:bg-white/30 sm:inline-flex"
              >
                <Camera className="h-4 w-4 text-primary" aria-hidden="true" />
                <span>Scan Food</span>
              </Link>
              <Link
                href="/inventory/new"
                className="inline-flex items-center gap-1.5 rounded-full border border-accent bg-transparent px-3.5 py-1.5 text-sm font-semibold text-ink transition-colors hover:bg-accent/20"
              >
                <Plus className="h-4 w-4" aria-hidden="true" />
                <span>Add Item</span>
              </Link>
              <Link
                href="/notifications"
                aria-label={
                  unreadCount > 0
                    ? `Notifications (${unreadCount} unread)`
                    : 'Notifications'
                }
                className="relative inline-flex h-9 w-9 items-center justify-center rounded-full border border-transparent bg-transparent text-text-primary transition-colors hover:bg-white/30"
              >
                <Bell className="h-4 w-4" aria-hidden="true" />
                {unreadCount > 0 ? (
                  <span className="absolute -right-1 -top-1 flex h-4 min-w-[16px] items-center justify-center rounded-full bg-accent px-1 font-mono text-[10px] font-bold text-ink">
                    {unreadCount > 9 ? '9+' : unreadCount}
                  </span>
                ) : null}
              </Link>
            </div>
          </div>
        </header>

        <main id="main-content" className="mx-auto w-full max-w-7xl flex-1 px-4 py-6 sm:px-6 lg:px-8">
          {householdsError ? (
            <ErrorState
              title="Unable to load households"
              message={getErrorMessage(householdsError)}
              onRetry={() => void refetchHouseholds()}
            />
          ) : showOnboardingFallback ? (
            <div className="mx-auto max-w-2xl space-y-6 py-4">
              <Card>
                <CardHeader>
                  <div className="flex items-center gap-2">
                    <Home className="h-5 w-5 text-primary" aria-hidden="true" />
                    <CardTitle>Set Up Your First Household</CardTitle>
                  </div>
                  <CardDescription>
                    Freshly isolates inventory, expiry priorities, and analytics by household.
                    Create a new household or join an existing one with an invitation token.
                  </CardDescription>
                </CardHeader>
                <CardContent className="space-y-6">
                  <form onSubmit={handleFirstHouseholdCreate} className="space-y-3">
                    <FormField
                      id="onboarding-household-name"
                      label="Create a New Household"
                      required
                    >
                      <div className="flex flex-col gap-2 sm:flex-row">
                        <Input
                          id="onboarding-household-name"
                          value={newHouseholdName}
                          onChange={(e) => setNewHouseholdName(e.target.value)}
                          placeholder="e.g., Home Pantry"
                        />
                        <Button
                          type="submit"
                          isLoading={createHousehold.isPending}
                          loadingLabel="Creating..."
                        >
                          Create Household
                        </Button>
                      </div>
                    </FormField>
                  </form>

                  <div className="border-t border-border pt-4">
                    <form onSubmit={handleFirstJoin} className="space-y-3">
                      <FormField
                        id="onboarding-join-token"
                        label="Or Join an Existing Household"
                        hint="Paste an invitation token or link shared by a household owner."
                      >
                        <div className="flex flex-col gap-2 sm:flex-row">
                          <Input
                            id="onboarding-join-token"
                            value={joinToken}
                            onChange={(e) => setJoinToken(e.target.value)}
                            placeholder="Invitation token"
                          />
                          <Button type="submit" variant="secondary">
                            Open Invitation
                          </Button>
                        </div>
                      </FormField>
                    </form>
                  </div>
                </CardContent>
              </Card>
            </div>
          ) : (
            <>
              {activeHousehold ? (
                <div className="sr-only" aria-live="polite">
                  Active household: {activeHousehold.name}
                </div>
              ) : null}
              {children}
            </>
          )}
        </main>
      </div>
    </div>
  );
}
