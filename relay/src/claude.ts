import Anthropic from "@anthropic-ai/sdk";
import type { Task } from "./tasks.ts";

/** 返ってきたものが使えなかった（形が違う・断られた・途中で切れた）。 */
export class UnusableOutput extends Error {}

export function makeClient(apiKey: string): Anthropic {
  // 混雑（429 / 5xx）のときは、SDK が少し待って1回だけやり直す。
  return new Anthropic({ apiKey, timeout: 15_000, maxRetries: 1 });
}

/** 使えない返事なら、理由を添えて1回だけ書き直させる。 */
export async function run(client: Anthropic, task: Task, input: unknown): Promise<unknown> {
  // 字下げをすると、入れ子の深い入力が何千倍にもふくらみ、受け取る量の上限が効かなくなる。
  const material = JSON.stringify(input);
  const first = await ask(client, task, material);
  const problem = first === null ? "決められた JSON の形で返す。" : task.problem(first);
  if (problem === null) return first;

  const second = await ask(client, task, `${material}\n\n前の答えは使えなかった。${problem}`);
  if (second === null || task.problem(second) !== null) throw new UnusableOutput();
  return second;
}

async function ask(client: Anthropic, task: Task, content: string): Promise<any | null> {
  const message = await client.beta.messages.create({
    model: "claude-sonnet-5-6",
    max_tokens: 4000,
    system: task.prompt,
    messages: [{ role: "user", content }],
    output_config: {
      // 8つの会話で比べて、low でも質問・返信の質が十分で、いちばん速かった。
      effort: "low",
      format: { type: "json_schema", schema: task.schema },
    },
    // 安全側の判定で断られたときは、別のモデルに自動で引き継ぐ。
    betas: ["server-side-fallback-2026-07-01"],
    fallbacks: "default",
  });
  if (message.stop_reason !== "end_turn") return null;

  const text = message.content.map((block) => (block.type === "text" ? block.text : "")).join("");
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}
