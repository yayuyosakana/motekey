import { APIError } from "@anthropic-ai/sdk";
import { UnusableOutput } from "./claude.ts";
import { type Task, tasks } from "./tasks.ts";

export type RateLimiter = { limit(options: { key: string }): Promise<{ success: boolean }> };

export type Env = {
  ANTHROPIC_API_KEY: string;
  RELAY_TOKEN: string;
  PER_CLIENT: RateLimiter;
  TOTAL: RateLimiter;
};

const maxBodyBytes = 16_000;

/**
 * `POST /v1/<questions|reply|habit>` に材料の JSON を受け取り、Claude の答えの JSON を返す。
 * 会話の中身は、保存もログへの出力もしない。
 */
export async function handle(
  request: Request,
  env: Env,
  run: (task: Task, input: unknown) => Promise<unknown>,
): Promise<Response> {
  const name = new URL(request.url).pathname.match(/^\/v1\/(\w+)$/)?.[1] ?? "";
  if (!Object.hasOwn(tasks, name)) return failure(404, "not_found");
  if (request.method !== "POST") return failure(405, "method_not_allowed");
  if (!(await isSameSecret(request.headers.get("authorization") ?? "", `Bearer ${env.RELAY_TOKEN}`))) {
    return failure(401, "unauthorized");
  }

  const client = request.headers.get("cf-connecting-ip") ?? "unknown";
  if (!(await env.PER_CLIENT.limit({ key: client })).success) return failure(429, "busy");
  if (!(await env.TOTAL.limit({ key: "all" })).success) return failure(429, "busy");

  const body = await request.arrayBuffer();
  if (body.byteLength > maxBodyBytes) return failure(413, "too_large");
  let input: unknown;
  try {
    input = JSON.parse(new TextDecoder().decode(body));
  } catch {
    return failure(400, "invalid_json");
  }

  try {
    return Response.json(await run(tasks[name], input));
  } catch (error) {
    if (error instanceof UnusableOutput) return failure(422, "unusable_output");
    const status = error instanceof APIError ? error.status : undefined;
    console.error("claude_failed", name, status ?? (error as Error).name);
    return status === 429 || status === 529 ? failure(429, "busy") : failure(502, "upstream");
  }
}

function failure(status: number, error: string): Response {
  return Response.json({ error }, { status });
}

/** 長さや先頭の一致が応答時間に出ないよう、ハッシュにしてから比べる。 */
async function isSameSecret(a: string, b: string): Promise<boolean> {
  const digest = async (text: string) =>
    new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text)));
  const [x, y] = await Promise.all([digest(a), digest(b)]);
  return x.reduce((difference, byte, index) => difference | (byte ^ y[index]), 0) === 0;
}
