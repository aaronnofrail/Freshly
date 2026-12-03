import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import {
  apiRequest,
  getApiBaseUrl,
  getStoredSession,
  setStoredSession,
  subscribeSession,
} from './client';
import { ApiError, getErrorMessage } from './errors';

describe('API client and session helpers', () => {
  const originalFetch = global.fetch;

  beforeEach(() => {
    window.localStorage.clear();
    setStoredSession(null);
  });

  afterEach(() => {
    global.fetch = originalFetch;
    vi.restoreAllMocks();
  });

  it('returns default API base URL or configured NEXT_PUBLIC_API_BASE_URL without trailing slash', () => {
    const prev = process.env.NEXT_PUBLIC_API_BASE_URL;
    delete process.env.NEXT_PUBLIC_API_BASE_URL;
    expect(getApiBaseUrl()).toBe('http://localhost:8080/api/v1');

    process.env.NEXT_PUBLIC_API_BASE_URL = 'https://api.freshly.test/api/v1/';
    expect(getApiBaseUrl()).toBe('https://api.freshly.test/api/v1');

    if (prev === undefined) {
      delete process.env.NEXT_PUBLIC_API_BASE_URL;
    } else {
      process.env.NEXT_PUBLIC_API_BASE_URL = prev;
    }
  });

  it('defaults to the same-origin API path in production', () => {
    const previousBaseUrl = process.env.NEXT_PUBLIC_API_BASE_URL;
    delete process.env.NEXT_PUBLIC_API_BASE_URL;
    vi.stubEnv('NODE_ENV', 'production');

    try {
      expect(getApiBaseUrl()).toBe('/api/v1');
    } finally {
      if (previousBaseUrl === undefined) {
        delete process.env.NEXT_PUBLIC_API_BASE_URL;
      } else {
        process.env.NEXT_PUBLIC_API_BASE_URL = previousBaseUrl;
      }
      vi.unstubAllEnvs();
    }
  });

  it('resolves a relative API base URL against the current origin', async () => {
    const prev = process.env.NEXT_PUBLIC_API_BASE_URL;
    process.env.NEXT_PUBLIC_API_BASE_URL = '/api/v1';
    global.fetch = vi.fn().mockResolvedValue(
      new Response(JSON.stringify({ data: { ok: true } }), {
        status: 200,
        headers: { 'content-type': 'application/json' },
      }),
    );

    try {
      await apiRequest('/health');
      expect(global.fetch).toHaveBeenCalledWith(
        'http://localhost:3000/api/v1/health',
        expect.any(Object),
      );
    } finally {
      if (prev === undefined) {
        delete process.env.NEXT_PUBLIC_API_BASE_URL;
      } else {
        process.env.NEXT_PUBLIC_API_BASE_URL = prev;
      }
    }
  });

  it('persists session in localStorage and notifies subscribers', () => {
    const listener = vi.fn();
    const unsubscribe = subscribeSession(listener);

    setStoredSession({ accessToken: 'tok-1', refreshToken: 'ref-1' });
    expect(getStoredSession()).toEqual({ accessToken: 'tok-1', refreshToken: 'ref-1' });
    expect(listener).toHaveBeenCalledWith(
      { accessToken: 'tok-1', refreshToken: 'ref-1' },
      undefined,
    );

    unsubscribe();
    setStoredSession(null);
    expect(getStoredSession()).toBeNull();
  });

  it('attaches Authorization and Idempotency-Key headers and parses JSON envelope', async () => {
    setStoredSession({ accessToken: 'access-123', refreshToken: 'refresh-123' });

    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify({ data: { id: 'item-1' } }), {
        status: 200,
        headers: { 'content-type': 'application/json' },
      }),
    );
    global.fetch = fetchMock;

    const result = await apiRequest<{ id: string }>('/households/hh-1/inventory', {
      method: 'POST',
      body: { name: 'Apples' },
      query: { status: 'ACTIVE', empty: undefined },
      idempotencyKey: 'key-abc',
    });

    expect(result.data).toEqual({ id: 'item-1' });
    expect(fetchMock).toHaveBeenCalledTimes(1);
    const [url, init] = fetchMock.mock.calls[0] as [string, RequestInit];
    expect(url).toBe('http://localhost:8080/api/v1/households/hh-1/inventory?status=ACTIVE');
    expect((init.headers as Record<string, string>)['Authorization']).toBe('Bearer access-123');
    expect((init.headers as Record<string, string>)['Idempotency-Key']).toBe('key-abc');
  });

  it('handles 204 No Content without parsing JSON', async () => {
    setStoredSession({ accessToken: 'access-123', refreshToken: 'refresh-123' });
    global.fetch = vi.fn().mockResolvedValue(new Response(null, { status: 204 }));

    const result = await apiRequest<void>('/inventory/item-1', { method: 'DELETE' });
    expect(result.data).toBeUndefined();
  });

  it('throws ApiError with structured error details and formats via getErrorMessage', async () => {
    global.fetch = vi.fn().mockResolvedValue(
      new Response(
        JSON.stringify({
          error: {
            code: 'VALIDATION_ERROR',
            message: 'Invalid payload',
            details: [{ field: 'name', code: 'REQUIRED', message: 'Name is required.' }],
          },
        }),
        { status: 422, headers: { 'content-type': 'application/json' } },
      ),
    );

    try {
      await apiRequest('/households', { method: 'POST', body: {} });
      expect.unreachable('Expected apiRequest to throw');
    } catch (err) {
      expect(err).toBeInstanceOf(ApiError);
      expect(getErrorMessage(err)).toBe('Invalid payload (Name is required.)');
    }
  });

  it('refreshes access token on 401 and retries once', async () => {
    setStoredSession({ accessToken: 'expired-tok', refreshToken: 'refresh-tok' });

    const fetchMock = vi
      .fn()
      .mockResolvedValueOnce(new Response(null, { status: 401 }))
      .mockResolvedValueOnce(
        new Response(
          JSON.stringify({
            data: {
              access_token: 'fresh-tok',
              refresh_token: 'refresh-tok-2',
            },
          }),
          { status: 200, headers: { 'content-type': 'application/json' } },
        ),
      )
      .mockResolvedValueOnce(
        new Response(JSON.stringify({ data: { ok: true } }), {
          status: 200,
          headers: { 'content-type': 'application/json' },
        }),
      );

    global.fetch = fetchMock;

    const res = await apiRequest<{ ok: boolean }>('/users/me');
    expect(res.data).toEqual({ ok: true });
    expect(fetchMock).toHaveBeenCalledTimes(3);
    expect(getStoredSession()).toEqual({
      accessToken: 'fresh-tok',
      refreshToken: 'refresh-tok-2',
    });
  });
});
