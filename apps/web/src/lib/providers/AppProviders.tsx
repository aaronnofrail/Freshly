'use client';

import React, { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';
import { usePathname } from 'next/navigation';
import { QueryClient, QueryClientProvider, useQuery, useQueryClient } from '@tanstack/react-query';
import {
  getStoredSession,
  refreshAccessSession,
  setStoredSession,
  subscribeSession,
} from '@/lib/api/client';
import { authApi, householdsApi } from '@/lib/api/endpoints';
import type { AuthResponse, Household, User } from '@/lib/api/types';

// ============================================================================
// Toast Context
// ============================================================================
export interface ToastMessage {
  id: string;
  title: string;
  description?: string;
  variant: 'success' | 'error' | 'info';
}

interface ToastContextValue {
  toasts: ToastMessage[];
  pushToast: (toast: Omit<ToastMessage, 'id'>) => void;
  dismissToast: (id: string) => void;
}

const ToastContext = createContext<ToastContextValue | null>(null);

export function useToast() {
  const ctx = useContext(ToastContext);
  if (!ctx) {
    throw new Error('useToast must be used within AppProviders');
  }
  return ctx;
}

function ToastProvider({ children }: { children: React.ReactNode }) {
  const [toasts, setToasts] = useState<ToastMessage[]>([]);

  const dismissToast = useCallback((id: string) => {
    setToasts((prev) => prev.filter((t) => t.id !== id));
  }, []);

  const pushToast = useCallback(
    (toast: Omit<ToastMessage, 'id'>) => {
      const id = `toast-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`;
      setToasts((prev) => [...prev.slice(-3), { ...toast, id }]);
      const duration = toast.variant === 'error' ? 7000 : 4500;
      setTimeout(() => {
        dismissToast(id);
      }, duration);
    },
    [dismissToast],
  );

  return (
    <ToastContext.Provider value={{ toasts, pushToast, dismissToast }}>
      {children}
      <div
        aria-live="polite"
        aria-atomic="false"
        className="pointer-events-none fixed bottom-20 right-4 z-50 flex w-full max-w-sm flex-col gap-2 md:bottom-6"
      >
        {toasts.map((toast) => {
          const borderColor =
            toast.variant === 'error'
              ? 'border-error'
              : toast.variant === 'success'
                ? 'border-success'
                : 'border-info';
          const badgeColor =
            toast.variant === 'error'
              ? 'bg-error text-white'
              : toast.variant === 'success'
                ? 'bg-success text-white'
                : 'bg-info text-white';

          return (
            <div
              key={toast.id}
              role={toast.variant === 'error' ? 'alert' : 'status'}
              className={`pointer-events-auto flex items-start justify-between gap-3 rounded-card border ${borderColor} bg-surface p-3 shadow-popover`}
            >
              <div className="min-w-0 flex-1">
                <div className="flex items-center gap-2">
                  <span className={`inline-block rounded px-1.5 py-0.5 text-[11px] font-semibold uppercase ${badgeColor}`}>
                    {toast.variant}
                  </span>
                  <p className="text-sm font-semibold text-text-primary">{toast.title}</p>
                </div>
                {toast.description ? (
                  <p className="mt-1 text-xs text-text-secondary">{toast.description}</p>
                ) : null}
              </div>
              <button
                type="button"
                onClick={() => dismissToast(toast.id)}
                className="rounded-control-sm px-2 py-1 text-xs font-medium text-text-secondary hover:bg-background hover:text-text-primary"
                aria-label="Dismiss notification"
              >
                Close
              </button>
            </div>
          );
        })}
      </div>
    </ToastContext.Provider>
  );
}

// ============================================================================
// Auth & Household Context
// ============================================================================
interface AuthContextValue {
  user: User | null;
  isLoading: boolean;
  isAuthenticated: boolean;
  setAuthSession: (auth: AuthResponse) => void;
  refreshUser: () => Promise<void>;
  logout: () => Promise<void>;
}

const AuthContext = createContext<AuthContextValue | null>(null);

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used within AppProviders');
  return ctx;
}

interface HouseholdContextValue {
  households: Household[];
  activeHousehold: Household | null;
  activeHouseholdId: string | null;
  isLoading: boolean;
  error: unknown;
  switchHousehold: (householdId: string) => void;
  refetchHouseholds: () => Promise<unknown>;
}

const HouseholdContext = createContext<HouseholdContextValue | null>(null);

export function useHousehold() {
  const ctx = useContext(HouseholdContext);
  if (!ctx) throw new Error('useHousehold must be used within AppProviders');
  return ctx;
}

const ACTIVE_HOUSEHOLD_KEY_PREFIX = 'freshly.active_household.';

function AuthAndHouseholdProvider({ children }: { children: React.ReactNode }) {
  const queryClient = useQueryClient();
  const [user, setUser] = useState<User | null>(null);
  const [authLoading, setAuthLoading] = useState(true);
  const [activeHouseholdId, setActiveHouseholdId] = useState<string | null>(null);

  const loadUser = useCallback(async () => {
    const existing = getStoredSession();
    setAuthLoading(existing !== null);
    try {
      if (!existing) {
        // Attempt cookie-based refresh silently in case an HttpOnly cookie exists
        const refreshed = await refreshAccessSession();
        if (!refreshed) {
          setUser(null);
          return;
        }
      }
      const me = await authApi.getAuthMe();
      setUser(me.data);
    } catch {
      setUser(null);
      setStoredSession(null);
    } finally {
      setAuthLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadUser();
    const unsubscribe = subscribeSession((session, authResponse) => {
      if (authResponse?.user) {
        setUser(authResponse.user);
      } else if (!session) {
        setUser(null);
        setActiveHouseholdId(null);
        queryClient.clear();
      }
    });
    return unsubscribe;
  }, [loadUser, queryClient]);

  const setAuthSession = useCallback(
    (auth: AuthResponse) => {
      setStoredSession(
        {
          accessToken: auth.access_token,
          refreshToken: auth.refresh_token ?? '',
        },
        auth,
      );
      setUser(auth.user);
      queryClient.invalidateQueries();
    },
    [queryClient],
  );

  const logout = useCallback(async () => {
    try {
      await authApi.logout();
    } finally {
      setUser(null);
      setActiveHouseholdId(null);
      queryClient.clear();
    }
  }, [queryClient]);

  const householdsQuery = useQuery({
    queryKey: ['households', user?.id],
    queryFn: () => householdsApi.list({ status: 'ACTIVE', limit: 50 }),
    enabled: Boolean(user),
    staleTime: 60_000,
  });

  const households = useMemo(
    () => householdsQuery.data?.data ?? [],
    [householdsQuery.data],
  );

  useEffect(() => {
    if (!user) {
      setActiveHouseholdId(null);
      return;
    }
    if (households.length === 0) {
      setActiveHouseholdId(null);
      return;
    }
    const storageKey = `${ACTIVE_HOUSEHOLD_KEY_PREFIX}${user.id}`;
    const storedId =
      typeof window !== 'undefined' ? window.localStorage.getItem(storageKey) : null;

    if (activeHouseholdId && households.some((h) => h.id === activeHouseholdId)) {
      return;
    }
    if (storedId && households.some((h) => h.id === storedId)) {
      setActiveHouseholdId(storedId);
      return;
    }
    const first = households[0];
    if (first) {
      setActiveHouseholdId(first.id);
      if (typeof window !== 'undefined') {
        window.localStorage.setItem(storageKey, first.id);
      }
    }
  }, [user, households, activeHouseholdId]);

  const switchHousehold = useCallback(
    (householdId: string) => {
      if (householdId === activeHouseholdId) return;
      setActiveHouseholdId(householdId);
      if (user && typeof window !== 'undefined') {
        window.localStorage.setItem(`${ACTIVE_HOUSEHOLD_KEY_PREFIX}${user.id}`, householdId);
      }
      // Invalidate all household-scoped caches so stale data never leaks across households
      void queryClient.invalidateQueries({ queryKey: ['inventory'] });
      void queryClient.invalidateQueries({ queryKey: ['expiry-priorities'] });
      void queryClient.invalidateQueries({ queryKey: ['planner'] });
      void queryClient.invalidateQueries({ queryKey: ['analytics'] });
      void queryClient.invalidateQueries({ queryKey: ['storage-locations'] });
      void queryClient.invalidateQueries({ queryKey: ['household-detail'] });
      void queryClient.invalidateQueries({ queryKey: ['household-members'] });
      void queryClient.invalidateQueries({ queryKey: ['household-invitations'] });
      void queryClient.invalidateQueries({ queryKey: ['notifications'] });
    },
    [activeHouseholdId, queryClient, user],
  );

  const activeHousehold = useMemo(
    () => households.find((h) => h.id === activeHouseholdId) ?? null,
    [households, activeHouseholdId],
  );

  const authValue = useMemo<AuthContextValue>(
    () => ({
      user,
      isLoading: authLoading,
      isAuthenticated: Boolean(user),
      setAuthSession,
      refreshUser: loadUser,
      logout,
    }),
    [user, authLoading, setAuthSession, loadUser, logout],
  );

  const householdValue = useMemo<HouseholdContextValue>(
    () => ({
      households,
      activeHousehold,
      activeHouseholdId,
      isLoading: householdsQuery.isLoading,
      error: householdsQuery.error,
      switchHousehold,
      refetchHouseholds: householdsQuery.refetch,
    }),
    [
      households,
      activeHousehold,
      activeHouseholdId,
      householdsQuery.isLoading,
      householdsQuery.error,
      switchHousehold,
      householdsQuery.refetch,
    ],
  );

  return (
    <AuthContext.Provider value={authValue}>
      <HouseholdContext.Provider value={householdValue}>{children}</HouseholdContext.Provider>
    </AuthContext.Provider>
  );
}

export function AppProviders({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  const [queryClient] = useState(
    () =>
      new QueryClient({
        defaultOptions: {
          queries: {
            retry: 1,
            refetchOnWindowFocus: false,
            staleTime: 30_000,
          },
        },
      }),
  );

  return (
    <QueryClientProvider client={queryClient}>
      <ToastProvider>
        {pathname === '/demo' ? (
          children
        ) : (
          <AuthAndHouseholdProvider>{children}</AuthAndHouseholdProvider>
        )}
      </ToastProvider>
    </QueryClientProvider>
  );
}
