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
        stage: "sync_chat_get",
        message: "device_id is required",
        detail: "缺少查询参数 device_id。",
        retryable: false,
      },
      request,
    );
  }

  const { data, error } = await supabase
    .from("chat_histories")
    .select("step_id, messages")
    .eq("device_id", deviceId);

  if (error) {
    console.warn("sync/chat GET error:", error);
    return jsonError(
      {
        status: 500,
        code: "CHAT_SYNC_READ_FAILED",
        stage: "sync_chat_get",
        message: "读取聊天记录失败",
        detail: error.message,
        retryable: true,
      },
      request,
    );
  }

  const history: Record<string, unknown[]> = {};
  for (const row of data || []) {
    history[row.step_id] = row.messages;
  }

  return jsonOk({ history }, request);
}

export async function PUT(request: NextRequest) {
  let payload: { device_id?: string; history?: Record<string, unknown[]> };
  try {
    payload = await request.json();
  } catch (err) {
    return jsonError(
      {
        status: 400,
        code: "INVALID_JSON",
        stage: "sync_chat_put",
        message: "请求体不是合法 JSON",
        detail: err instanceof Error ? err.message : String(err),
        retryable: false,
      },
      request,
    );
  }

  const { device_id, history } = payload;
  if (!device_id) {
    return jsonError(
      {
        status: 400,
        code: "DEVICE_ID_REQUIRED",
        stage: "sync_chat_put",
        message: "device_id is required",
        detail: "缺少请求字段 device_id。",
        retryable: false,
      },
      request,
    );
  }

  if (!history || typeof history !== "object") {
    return jsonError(
      {
        status: 400,
        code: "CHAT_HISTORY_REQUIRED",
        stage: "sync_chat_put",
        message: "history is required",
        detail: "缺少请求字段 history。",
        retryable: false,
      },
      request,
    );
  }

  const rows = Object.entries(history).map(([step_id, messages]) => ({
    device_id,
    step_id,
    messages,
    updated_at: new Date().toISOString(),
  }));

  const { error } = await supabase.from("chat_histories").upsert(rows, {
    onConflict: "device_id, step_id",
  });

  if (error) {
    console.warn("sync/chat PUT error:", error);
    return jsonError(
      {
        status: 500,
        code: "CHAT_SYNC_WRITE_FAILED",
        stage: "sync_chat_put",
        message: "保存聊天记录失败",
        detail: error.message,
        retryable: true,
      },
      request,
    );
  }

  return jsonOk({ ok: true }, request);
}
