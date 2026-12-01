import type { ErrorDetail, ErrorResponse } from './types';

export class ApiError extends Error {
  public readonly status: number;
  public readonly code: string;
  public readonly details: ErrorDetail[];

  constructor(
    status: number,
    code: string,
    message: string,
    details: ErrorDetail[] = [],
  ) {
    super(message);
    this.name = 'ApiError';
    this.status = status;
    this.code = code;
    this.details = details;
  }

  static async fromResponse(response: Response): Promise<ApiError> {
    const contentType = response.headers.get('content-type') ?? '';
    if (contentType.includes('application/json')) {
      try {
        const body = (await response.json()) as Partial<ErrorResponse>;
        if (body.error && typeof body.error.message === 'string') {
          return new ApiError(
            response.status,
            body.error.code ?? `HTTP_${response.status}`,
            body.error.message,
            Array.isArray(body.error.details) ? body.error.details : [],
          );
        }
      } catch {
        // Fallback to status text below
      }
    }

    return new ApiError(
      response.status,
      `HTTP_${response.status}`,
      response.statusText || 'Request failed. Please try again.',
    );
  }
}

export function getErrorMessage(error: unknown, fallback = 'Something went wrong. Please try again.'): string {
  if (error instanceof ApiError) {
    if (error.details.length > 0) {
      const detailMsg = error.details.map((d) => d.message).filter(Boolean).join(' ');
      return detailMsg ? `${error.message} (${detailMsg})` : error.message;
    }
    return error.message;
  }
  if (error instanceof Error && error.message) {
    return error.message;
  }
  return fallback;
}
