import { describe, expect, it, vi } from "vitest";

vi.mock("@/lib/server-ai", () => ({
  parseRole: vi.fn(async () => ({ keywords: ["\u524d\u7aef"], responsibilities: ["\u524d\u7aef"], toneHint: "\u524d\u7aef" })),
  generateResume: vi.fn(async (draft) => ({ ...draft, generated: true })),
  rewriteBlock: vi.fn(async () => ({ content: "\u4f18\u5316\u540e\u7684\u5185\u5bb9" })),
  streamAssistChat: vi.fn(async () => new ReadableStream<Uint8Array>()),
}));

vi.mock("@/lib/resume-html", () => ({
  renderResumeHtml: vi.fn(() => "<html><body>resume</body></html>"),
}));

vi.mock("puppeteer-core", () => ({
  default: {
    launch: vi.fn(async () => ({
      newPage: vi.fn(async () => ({
        setContent: vi.fn(async () => undefined),
        pdf: vi.fn(async () => new Uint8Array([1, 2, 3])),
      })),
      close: vi.fn(async () => undefined),
    })),
  },
}));

const jsonRequest = (body: unknown, requestId = "route-req") =>
  new Request("http://localhost/api/test", {
    method: "POST",
    headers: { "Content-Type": "application/json", "X-Request-ID": requestId },
    body: JSON.stringify(body),
  });

describe("resume-generator API route contracts", () => {
  it("role-parse includes request id on success", async () => {
    const route = await import("./role-parse/route");
    const response = await route.POST(jsonRequest({ roleName: "\u4f18\u5316\u540e\u7684\u5185\u5bb9" }) as never);
    const body = await response.json();

    expect(response.headers.get("X-Request-ID")).toBe("route-req");
    expect(body.request_id).toBe("route-req");
    expect(body.keywords).toEqual(["\u524d\u7aef"]);
  });

  it("resume-generate includes request id on success", async () => {
    const route = await import("./resume-generate/route");
    const response = await route.POST(jsonRequest({ targetRole: { roleName: "\u524d\u7aef" } }) as never);
    const body = await response.json();

    expect(response.headers.get("X-Request-ID")).toBe("route-req");
    expect(body.request_id).toBe("route-req");
    expect(body.generated).toBe(true);
  });

  it("resume-rewrite includes request id on success", async () => {
    const route = await import("./resume-rewrite/route");
    const response = await route.POST(jsonRequest({ original: "\u4e13\u4e1a" }) as never);
    const body = await response.json();

    expect(response.headers.get("X-Request-ID")).toBe("route-req");
    expect(body.request_id).toBe("route-req");
    expect(body.content).toBe("\u4f18\u5316\u540e\u7684\u5185\u5bb9");
  });

  it("chat-assist includes request id on stream responses", async () => {
    const route = await import("./chat-assist/route");
    const response = await route.POST(jsonRequest({ history: [] }, "chat-req") as never);

    expect(response.headers.get("X-Request-ID")).toBe("chat-req");
    expect(response.headers.get("Content-Type")).toBe("text/event-stream");
  });

  it("export-pdf includes request id on PDF responses", async () => {
    const route = await import("./export-pdf/route");
    const response = await route.POST(jsonRequest({ draft: { targetRole: { roleName: "resume" } } }, "pdf-req") as never);

    expect(response.headers.get("X-Request-ID")).toBe("pdf-req");
    expect(response.headers.get("Content-Type")).toBe("application/pdf");
  });

  it("invalid JSON returns the unified error envelope", async () => {
    const route = await import("./role-parse/route");
    const response = await route.POST(
      new Request("http://localhost/api/role-parse", {
        method: "POST",
        headers: { "X-Request-ID": "bad-json" },
        body: "{",
      }) as never,
    );
    const body = await response.json();

    expect(response.status).toBe(500);
    expect(response.headers.get("X-Request-ID")).toBe("bad-json");
    expect(body).toMatchObject({
      code: "ROLE_PARSE_FAILED",
      stage: "role_parse",
      retryable: true,
      request_id: "bad-json",
    });
  });
});
