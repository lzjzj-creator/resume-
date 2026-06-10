import { jsonError, jsonOk } from "@/lib/api-error";

export async function POST(request: Request) {
  const apiKey = process.env.OPENAI_API_KEY;
  const baseUrl = process.env.OPENAI_BASE_URL || "https://dashscope.aliyuncs.com/compatible-mode/v1";
  const model = process.env.OPENAI_MODEL || "qwen3-omni-flash";

  if (!apiKey) {
    return jsonError(
      {
        status: 503,
        code: "AI_API_KEY_MISSING",
        stage: "test_connection",
        message: "未配置 API Key",
        detail: "请在环境变量 OPENAI_API_KEY 中配置生成助手的模型密钥。",
        retryable: false,
      },
      request,
    );
  }

  try {
    const response = await fetch(`${baseUrl}/chat/completions`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${apiKey}`,
      },
      body: JSON.stringify({
        model,
        messages: [{ role: "user", content: "ping" }],
        max_tokens: 5,
      }),
    });

    if (!response.ok) {
      const text = await response.text();
      return jsonError(
        {
          status: 502,
          code: "AI_UPSTREAM_ERROR",
          stage: "test_connection",
          message: `API 响应异常 (${response.status})`,
          detail: text,
          retryable: response.status >= 500 || response.status === 429,
        },
        request,
      );
    }

    return jsonOk({ ok: true }, request);
  } catch (err) {
    return jsonError(
      {
        status: 503,
        code: "AI_CONNECTION_FAILED",
        stage: "test_connection",
        message: "连接失败",
        detail: err instanceof Error ? err.message : String(err),
        retryable: true,
      },
      request,
    );
  }
}
