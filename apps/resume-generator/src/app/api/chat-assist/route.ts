import { NextRequest } from "next/server";
import { jsonError, requestIdFromRequest } from "@/lib/api-error";
import { streamAssistChat } from "@/lib/server-ai";

export async function POST(request: NextRequest) {
  const requestId = requestIdFromRequest(request);

  try {
    const body = await request.json();
    const config = {
      apiKey: process.env.OPENAI_API_KEY || "",
      baseUrl: process.env.OPENAI_BASE_URL || "https://dashscope.aliyuncs.com/compatible-mode/v1",
      model: process.env.OPENAI_MODEL || "qwen3-omni-flash",
    };

    const stream = await streamAssistChat(body, config, body.history || []);

    return new Response(stream, {
      headers: {
        "Content-Type": "text/event-stream",
        "Cache-Control": "no-cache",
        Connection: "keep-alive",
        "X-Request-ID": requestId,
      },
    });
  } catch (err) {
    return jsonError(
      {
        status: 500,
        code: "CHAT_ASSIST_FAILED",
        stage: "chat_assist",
        message: "AI 助手请求失败",
        detail: err instanceof Error ? err.message : String(err),
        retryable: true,
      },
      requestId,
    );
  }
}
