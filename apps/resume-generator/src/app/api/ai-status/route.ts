import { jsonOk } from "@/lib/api-error";

export async function GET(request: Request) {
  const configured = !!process.env.OPENAI_API_KEY;
  return jsonOk({ configured }, request);
}
