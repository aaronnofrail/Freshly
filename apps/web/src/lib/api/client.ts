import { ApiError } from './errors';
import type { ApiEnvelope, AuthResponse } from './types';

const DEFAULT_DEV_API_BASE_URL = 'http://localhost:8080/api/v1';
const DEFAULT_PROD_API_BASE_URL = '/api/v1';

export function getApiBaseUrl(): string {
  const configured = process.env.NEXT_PUBLIC_API_BASE_URL;
  if (configured && configured.trim().length > 0) {
    return configured.replace(/\/+$/, '');
  }
  return process.env.NODE_ENV === 'production'
    ? DEFAULT_PROD_API_BASE_URL
    : DEFAULT_DEV_API_BASE_URL;
}

export interface StoredSession {
  accessToken: string;
  refreshToken: string;
}

const SESSION_STORAGE_KEY = 'freshly.auth.session';

let memorySession: StoredSession | null = null;
let refreshInFlight: Promise<StoredSession | null> | null = null;

type SessionListener = (session: StoredSession | null, authResponse?: AuthResponse) => void;
const sessionListeners = new Set<SessionListener>();

export function subscribeSession(listener: SessionListener): () => void {
  sessionListeners.add(listener);
  return () => {
    sessionListeners.delete(listener);
  };
}

function notifySessionListeners(session: StoredSession | null, authResponse?: AuthResponse) {
  for (const listener of sessionListeners) {
    listener(session, authResponse);
  }
}

export function getStoredSession(): StoredSession | null {
  if (memorySession) {
    return memorySession;
  }
  if (typeof window === 'undefined') {
    return null;
  }
  try {
    const raw = window.localStorage.getItem(SESSION_STORAGE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<StoredSession>;
    if (typeof parsed.accessToken === 'string' && parsed.accessToken.length > 0) {
      memorySession = {
        accessToken: parsed.accessToken,
        refreshToken: typeof parsed.refreshToken === 'string' ? parsed.refreshToken : '',
      };
      return memorySession;
    }
  } catch {
    // Ignore corrupt storage
  }
  return null;
}

export function setStoredSession(session: StoredSession | null, authResponse?: AuthResponse): void {
  memorySession = session;
  if (typeof window !== 'undefined') {
    try {
      if (session) {
        window.localStorage.setItem(SESSION_STORAGE_KEY, JSON.stringify(session));
      } else {
        window.localStorage.removeItem(SESSION_STORAGE_KEY);
      }
    } catch {
      // Ignore storage quota errors
    }
  }
  notifySessionListeners(session, authResponse);
}

export function createIdempotencyKey(): string {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return crypto.randomUUID();
  }
  return `idemp-${Date.now()}-${Math.random().toString(36).slice(2, 12)}`;
}

const AUTH_EXEMPT_REFRESH_PATHS = new Set([
  '/auth/login',
  '/auth/register',
  '/auth/google',
  '/auth/refresh',
  '/auth/forgot-password',
  '/auth/reset-password',
  '/auth/verify-email',
]);

async function executeRefresh(): Promise<StoredSession | null> {
  const current = getStoredSession();
  const baseUrl = getApiBaseUrl();

  try {
    const response = await fetch(`${baseUrl}/auth/refresh`, {
      method: 'POST',
      credentials: 'include',
      headers: {
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify(
        current?.refreshToken ? { refresh_token: current.refreshToken } : {},
      ),
    });

    if (!response.ok) {
      setStoredSession(null);
      return null;
    }

    const payload = (await response.json()) as ApiEnvelope<AuthResponse>;
    if (!payload.data?.access_token) {
      setStoredSession(null);
      return null;
    }

    const nextSession: StoredSession = {
      accessToken: payload.data.access_token,
      refreshToken: payload.data.refresh_token ?? current?.refreshToken ?? '',
    };
    setStoredSession(nextSession, payload.data);
    return nextSession;
  } catch {
    setStoredSession(null);
    return null;
  }
}

export async function refreshAccessSession(): Promise<StoredSession | null> {
  if (!refreshInFlight) {
    refreshInFlight = executeRefresh().finally(() => {
      refreshInFlight = null;
    });
  }
  return refreshInFlight;
}

export interface RequestOptions {
  method?: 'GET' | 'POST' | 'PATCH' | 'PUT' | 'DELETE';
  body?: unknown;
  query?: Record<string, string | number | boolean | undefined | null>;
  headers?: Record<string, string>;
  skipAuth?: boolean;
  idempotencyKey?: string;
  signal?: AbortSignal;
}

function buildUrl(path: string, query?: RequestOptions['query']): string {
  const base = getApiBaseUrl();
  const normalizedPath = path.startsWith('/') ? path : `/${path}`;
  const url = base.startsWith('/')
    ? new URL(`${base}${normalizedPath}`, window.location.origin)
    : new URL(`${base}${normalizedPath}`);

  if (query) {
    for (const [key, value] of Object.entries(query)) {
      if (value !== undefined && value !== null && value !== '') {
        url.searchParams.set(key, String(value));
      }
    }
  }

  return url.toString();
}

export async function apiRequest<T>(
  path: string,
  options: RequestOptions = {},
): Promise<ApiEnvelope<T>> {
  const {
    method = 'GET',
    body,
    query,
    headers = {},
    skipAuth = false,
    idempotencyKey,
    signal,
  } = options;

  const url = buildUrl(path, query);
  const isFormData = typeof FormData !== 'undefined' && body instanceof FormData;

  const buildHeaders = (token?: string): HeadersInit => {
    const h: Record<string, string> = {
      Accept: 'application/json',
      ...headers,
    };
    if (!isFormData && body !== undefined) {
      h['Content-Type'] = 'application/json';
    }
    if (!skipAuth && token) {
      h['Authorization'] = `Bearer ${token}`;
    }
    if (idempotencyKey) {
      h['Idempotency-Key'] = idempotencyKey;
    }
    return h;
  };

  const session = getStoredSession();
  const requestBody =
    body === undefined ? undefined : isFormData ? (body as FormData) : JSON.stringify(body);

  let response = await fetch(url, {
    method,
    credentials: 'include',
    headers: buildHeaders(session?.accessToken),
    body: requestBody,
    signal,
  });

  if (
    response.status === 401 &&
    !skipAuth &&
    !AUTH_EXEMPT_REFRESH_PATHS.has(path)
  ) {
    const refreshed = await refreshAccessSession();
    if (refreshed?.accessToken) {
      response = await fetch(url, {
        method,
        credentials: 'include',
        headers: buildHeaders(refreshed.accessToken),
        body: requestBody,
        signal,
      });
    }
  }

  if (!response.ok) {
    throw await ApiError.fromResponse(response);
  }

  if (response.status === 204) {
    return { data: undefined as T };
  }

  const text = await response.text();
  if (!text) {
    return { data: undefined as T };
  }
  return JSON.parse(text) as ApiEnvelope<T>;
}
