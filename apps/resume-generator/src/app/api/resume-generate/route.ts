import { NextRequest } from "next/server";
import { jsonError, jsonOk } from "@/lib/api-error";
import { withHeuristicOverride } from "@/lib/heuristic-override";
import { generateResume as generateResumeDraft } from "@/lib/server-ai";

export async function POST(request: NextRequest) {
  try {
    const forceHeuristic = request.headers.get("X-Smoke-Test") === "1";
    const draft = await request.json();
    const result = await withHeuristicOverride(forceHeuristic, () => generateResumeDraft(draft));
    return jsonOk(result as unknown as Record<string, unknown>, request);
  } catch (err) {
    return jsonError(
      {
        status: 500,
        code: "RESUME_GENERATE_FAILED",
        stage: "resume_generate",
        message: "\u751f\u6210\u7b80\u5386\u5931\u8d25",
        detail: err instanceof Error ? err.message : String(err),
        retryable: true,
      },
      request,
    );
  }
}
