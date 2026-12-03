import React from 'react';
import { render, screen } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { usePathname } from 'next/navigation';
import { refreshAccessSession, setStoredSession } from '@/lib/api/client';
import { AppProviders, useAuth } from './AppProviders';

vi.mock('next/navigation', () => ({
  usePathname: vi.fn(() => '/'),
}));
vi.mock('@/lib/api/client', async (importOriginal) => {
  const actual = await importOriginal<typeof import('@/lib/api/client')>();
  return {
    ...actual,
    refreshAccessSession: vi.fn(() => new Promise<null>(() => {})),
  };
});

function AuthStatus() {
  const { isAuthenticated, isLoading } = useAuth();
  return (
    <output>
      {isLoading ? 'loading' : isAuthenticated ? 'authenticated' : 'unauthenticated'}
    </output>
  );
}

describe('AppProviders auth bootstrap', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    vi.mocked(usePathname).mockReturnValue('/');
    window.localStorage.clear();
    setStoredSession(null);
    vi.stubGlobal('fetch', vi.fn(() => new Promise<Response>(() => {})));
  });

  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('does not block unauthenticated routes while cookie refresh is pending', async () => {
    render(
      <AppProviders>
        <AuthStatus />
      </AppProviders>,
    );

    expect(await screen.findByText('unauthenticated')).toBeInTheDocument();
  });

  it('does not bootstrap auth or make a network request on the public demo route', async () => {
    vi.mocked(usePathname).mockReturnValue('/demo');
    render(
      <AppProviders>
        <p>Demo content</p>
      </AppProviders>,
    );

    expect(await screen.findByText('Demo content')).toBeInTheDocument();
    expect(refreshAccessSession).not.toHaveBeenCalled();
  });
});
