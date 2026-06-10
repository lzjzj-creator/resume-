import { describe, expect, it } from "vitest";
import { ClientApiError, apiErrorFromResponse, formatClientApiError } from "./client-api-error";

describe("client-api-error", () => {
  it("parses unified error envelopes", async () => {
    const response = new Response(
      JSON.stringify({
        code: "ROLE_PARSE_FAILED",
        stage: "role_parse",
        message: "\u89e3\u6790\u5c97\u4f4d\u5931\u8d25",
        retryable: true,
        request_id: "req-body",
      }),
      { status: 500, headers: { "Content-Type": "application/json", "X-Request-ID": "req-header" } },
    );

    const error = await apiErrorFromResponse(response, "fallback");

    expect(error).toBeInstanceOf(ClientApiError);
    expect(error.message).toBe("\u89e3\u6790\u5c97\u4f4d\u5931\u8d25");
    expect(error.code).toBe("ROLE_PARSE_FAILED");
    expect(error.stage).toBe("role_parse");
    expect(error.requestId).toBe("req-body");
    expect(error.retryable).toBe(true);
    expect(error.status).toBe(500);
  });

  it("falls back to the response header request id", async () => {
    const response = new Response(JSON.stringify({ message: "failed" }), {
      status: 502,
      headers: { "Content-Type": "application/json", "X-Request-ID": "req-header" },
    });

    const error = await apiErrorFromResponse(response, "fallback");

    expect(error.requestId).toBe("req-header");
    expect(error.message).toBe("failed");
  });

  it("formats diagnostics for display", () => {
    const error = new ClientApiError("failed", {
      status: 500,
      code: "PDF_EXPORT_FAILED",
      stage: "export_pdf",
      requestId: "req-1",
    });

    expect(formatClientApiError(error, "fallback")).toContain("request_id=req-1");
    expect(formatClientApiError(error, "fallback")).toContain("PDF_EXPORT_FAILED");
  });
});
