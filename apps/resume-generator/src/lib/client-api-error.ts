export class ClientApiError extends Error {
  status?: number;
  code?: string;
  stage?: string;
  requestId?: string;
  retryable?: boolean;

  constructor(message: string, options: { status?: number; code?: string; stage?: string; requestId?: string; retryable?: boolean } = {}) {
    super(message);
    this.name = "ClientApiError";
    this.status = options.status;
    this.code = options.code;
    this.stage = options.stage;
    this.requestId = options.requestId;
    this.retryable = options.retryable;
  }
}

type ApiErrorPayload = {
  message?: unknown;
  detail?: unknown;
  code?: unknown;
  stage?: unknown;
  request_id?: unknown;
  retryable?: unknown;
};

const requestIdFromHeaders = (response: Response) =>
  response.headers.get("X-Request-ID") || response.headers.get("X-Correlation-ID") || undefined;

export async function apiErrorFromResponse(response: Response, fallbackMessage: string): Promise<ClientApiError> {
  const headerRequestId = requestIdFromHeaders(response);
  let payload: ApiErrorPayload | null = null;

  try {
    const contentType = response.headers.get("Content-Type") || "";
    if (contentType.includes("application/json")) {
      payload = (await response.json()) as ApiErrorPayload;
    }
  } catch {
    payload = null;
  }

  const message = typeof payload?.message === "string" && payload.message.trim() ? payload.message : fallbackMessage;
  const requestId = typeof payload?.request_id === "string" ? payload.request_id : headerRequestId;

  return new ClientApiError(message, {
    status: response.status,
    code: typeof payload?.code === "string" ? payload.code : undefined,
    stage: typeof payload?.stage === "string" ? payload.stage : undefined,
    requestId,
    retryable: typeof payload?.retryable === "boolean" ? payload.retryable : undefined,
  });
}

export function formatClientApiError(error: unknown, fallbackMessage: string): string {
  if (error instanceof ClientApiError) {
    const parts = [error.message || fallbackMessage];
    const diagnostics = [
      error.status ? `HTTP ${error.status}` : "",
      error.code || "",
      error.stage || "",
      error.requestId ? `request_id=${error.requestId}` : "",
    ].filter(Boolean);
    if (diagnostics.length > 0) {
      parts.push(`(${diagnostics.join(" ? ")})`);
    }
    return parts.join(" ");
  }

  if (error instanceof Error && error.message) {
    return error.message;
  }

  return fallbackMessage;
}
