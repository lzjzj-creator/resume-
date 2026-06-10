import { describe, expect, it } from "vitest";
import { jsonError, jsonOk, requestIdFromRequest } from "./api-error";

describe("api-error helpers", () => {
  it("uses an incoming request id when present", () => {
    const request = new Request("http://localhost/api/test", {
      headers: { "X-Request-ID": "req-from-client" },
    });

    expect(requestIdFromRequest(request)).toBe("req-from-client");
  });

  it("generates a request id when absent", () => {
    const request = new Request("http://localhost/api/test");

    expect(requestIdFromRequest(request)).toMatch(/^(req_|[0-9a-f-]{36}$)/);
  });

  it("adds request id to successful JSON responses", async () => {
    const response = jsonOk({ configured: true }, "req-ok");
    const body = await response.json();

    expect(response.headers.get("X-Request-ID")).toBe("req-ok");
    expect(body).toEqual({ configured: true, request_id: "req-ok" });
  });

  it("returns the unified error envelope and header", async () => {
    const response = jsonError(
      {
        status: 503,
        code: "AI_CONNECTION_FAILED",
        stage: "test_connection",
        message: "连接失败",
        detail: "timeout",
        retryable: true,
      },
      "req-error",
    );
    const body = await response.json();

    expect(response.status).toBe(503);
    expect(response.headers.get("X-Request-ID")).toBe("req-error");
    expect(body).toEqual({
      code: "AI_CONNECTION_FAILED",
      stage: "test_connection",
      message: "连接失败",
      detail: "timeout",
      retryable: true,
      request_id: "req-error",
    });
  });
});
