import { NextResponse } from "next/server";

export type ApiErrorPayload = {
  status: number;
  code: string;
  stage: string;
  message: string;
  detail?: string;
  retryable?: boolean;
};

export type ApiErrorEnvelope = {
  code: string;
  stage: string;
  message: string;
  detail: string;
  retryable: boolean;
  request_id: string;
};

const REQUEST_ID_HEADER = "X-Request-ID";

export function requestIdFromRequest(request?: Request): string {
  const incoming = request?.headers.get(REQUEST_ID_HEADER) ?? request?.headers.get("x-request-id");
  const trimmed = incoming?.trim();
  if (trimmed) {
    return trimmed;
  }

  if (typeof crypto !== "undefined" && "randomUUID" in crypto) {
    return crypto.randomUUID();
  }

  return `req_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 10)}`;
}

export function jsonOk<T extends Record<string, unknown>>(data: T, request?: Request | string, init?: ResponseInit) {
  const requestId = typeof request === "string" ? request : requestIdFromRequest(request);
  const headers = new Headers(init?.headers);
  headers.set(REQUEST_ID_HEADER, requestId);
  return NextResponse.json({ ...data, request_id: requestId }, { ...init, headers });
}

export function jsonError(payload: ApiErrorPayload, request?: Request | string) {
  const requestId = typeof request === "string" ? request : requestIdFromRequest(request);
  const body: ApiErrorEnvelope = {
    code: payload.code,
    stage: payload.stage,
    message: payload.message,
    detail: payload.detail ?? "",
    retryable: payload.retryable ?? false,
    request_id: requestId,
  };

  return NextResponse.json(body, {
    status: payload.status,
    headers: {
      [REQUEST_ID_HEADER]: requestId,
    },
  });
}
