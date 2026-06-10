import { NextRequest } from "next/server";
import { jsonError, jsonOk } from "@/lib/api-error";
import { withHeuristicOverride } from "@/lib/heuristic-override";
import { parseRole } from "@/lib/server-ai";

export async function POST(request: NextRequest) {
  try {
    const forceHeuristic = request.headers.get("X-Smoke-Test") === "1";
    const { roleName, jobDescription } = await request.json();
    const result = await withHeuristicOverride(forceHeuristic, () => parseRole(roleName || "", jobDescription || ""));
    return jsonOk(result as unknown as Record<string, unknown>, request);
  } catch (err) {
    return jsonError(
      {
        status: 500,
        code: "ROLE_PARSE_FAILED",
        stage: "role_parse",
        message: "\u89e3\u6790\u5c97\u4f4d\u5931\u8d25",
        detail: err instanceof Error ? err.message : String(err),
        retryable: true,
      },
      request,
    );
  }
}
