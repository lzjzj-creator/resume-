import { NextRequest } from "next/server";
import { jsonError, jsonOk } from "@/lib/api-error";
import { rewriteBlock } from "@/lib/server-ai";

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const result = await rewriteBlock(body);
    return jsonOk(result as unknown as Record<string, unknown>, request);
  } catch (err) {
    return jsonError(
      {
        status: 500,
        code: "RESUME_REWRITE_FAILED",
        stage: "resume_rewrite",
        message: "改写简历内容失败",
        detail: err instanceof Error ? err.message : String(err),
        retryable: true,
      },
      request,
    );
  }
}
