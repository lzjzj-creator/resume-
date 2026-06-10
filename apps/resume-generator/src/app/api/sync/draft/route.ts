import { NextRequest } from "next/server";
import { jsonError, jsonOk } from "@/lib/api-error";
import { supabase } from "@/lib/supabase";

export async function GET(request: NextRequest) {
  const deviceId = request.nextUrl.searchParams.get("device_id");
  if (!deviceId) {
    return jsonError(
      {
        status: 400,
        code: "DEVICE_ID_REQUIRED",
        stage: "sync_draft_get",
        message: "device_id is required",
        detail: "缺少查询参数 device_id。",
        retryable: false,
      },
      request,
    );
  }

  const { data, error } = await supabase
    .from("user_drafts")
    .select("draft_data")
    .eq("device_id", deviceId)
    .maybeSingle();

  if (error) {
    console.warn("sync/draft GET error:", error);
    return jsonError(
      {
        status: 500,
        code: "DRAFT_SYNC_READ_FAILED",
        stage: "sync_draft_get",
        message: "读取草稿失败",
        detail: error.message,
        retryable: true,
      },
      request,
    );
  }

  if (!data) {
    return jsonOk({ draft: null }, request, { status: 404 });
  }

  return jsonOk({ draft: data.draft_data }, request);
}

export async function PUT(request: NextRequest) {
  let payload: { device_id?: string; draft_data?: unknown };
  try {
    payload = await request.json();
  } catch (err) {
    return jsonError(
      {
        status: 400,
        code: "INVALID_JSON",
        stage: "sync_draft_put",
        message: "请求体不是合法 JSON",
        detail: err instanceof Error ? err.message : String(err),
        retryable: false,
      },
      request,
    );
  }

  const { device_id, draft_data } = payload;
  if (!device_id) {
    return jsonError(
      {
        status: 400,
        code: "DEVICE_ID_REQUIRED",
        stage: "sync_draft_put",
        message: "device_id is required",
        detail: "缺少请求字段 device_id。",
        retryable: false,
      },
      request,
    );
  }

  const { error } = await supabase.from("user_drafts").upsert(
    { device_id, draft_data, updated_at: new Date().toISOString() },
    { onConflict: "device_id" },
  );

  if (error) {
    console.warn("sync/draft PUT error:", error);
    return jsonError(
      {
        status: 500,
        code: "DRAFT_SYNC_WRITE_FAILED",
        stage: "sync_draft_put",
        message: "保存草稿失败",
        detail: error.message,
        retryable: true,
      },
      request,
    );
  }

  return jsonOk({ ok: true }, request);
}
