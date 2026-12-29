import assert from "node:assert/strict";
import { test } from "node:test";
import type Anthropic from "@anthropic-ai/sdk";
import { run, UnusableOutput } from "../src/claude.ts";
import { type Env, handle } from "../src/handler.ts";
import { tasks } from "../src/tasks.ts";

const allow = { limit: async () => ({ success: true }) };
const deny = { limit: async () => ({ success: false }) };
const env: Env = { ANTHROPIC_API_KEY: "k", RELAY_TOKEN: "secret", PER_CLIENT: allow, TOTAL: allow };

const post = (path = "/v1/reply", { token = "secret", body = "{}", method = "POST" } = {}) =>
  new Request(`https://relay.test${path}`, {
    method,
    headers: { authorization: `Bearer ${token}` },
    body: method === "POST" ? body : undefined,
  });

const status = async (request: Request, e = env, answer: () => Promise<unknown> = async () => ({ ok: true })) =>
  (await handle(request, e, answer)).status;

test("正しい合言葉と材料なら、答えをそのまま返す", async () => {
  const response = await handle(post(undefined, { body: '{"draft":"了解"}' }), env, async (task, input) => {
    assert.equal(task, tasks.reply);
    return input;
  });
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { draft: "了解" });
});

test("入口で断るもの", async () => {
  const never = () => assert.fail("Claude を呼んではいけない");
  assert.equal(await status(post("/v1/other"), env, never), 404);
  assert.equal(await status(post("/v1/toString"), env, never), 404);
  assert.equal(await status(post(undefined, { method: "GET" }), env, never), 405);
  assert.equal(await status(post(undefined, { token: "wrong" }), env, never), 401);
  assert.equal(await status(post(undefined, { body: "{" }), env, never), 400);
  assert.equal(await status(post(undefined, { body: JSON.stringify("あ".repeat(6000)) }), env, never), 413);
  assert.equal(await status(post(), { ...env, PER_CLIENT: deny }, never), 429);
  assert.equal(await status(post(), { ...env, TOTAL: deny }, never), 429);
});

test("Claude の失敗を、アプリが区別できる番号にする", async () => {
  assert.equal(await status(post(), env, async () => { throw new UnusableOutput(); }), 422);
  assert.equal(await status(post(), env, async () => { throw new Error("x"); }), 502);
});

/** 用意した答えを順に返す、にせの Claude。 */
function fakeClaude(...answers: { text: string; stop?: string }[]) {
  const sent: string[] = [];
  const create = async (body: any) => {
    sent.push(body.messages[0].content);
    const { text, stop = "end_turn" } = answers.shift()!;
    return { stop_reason: stop, content: [{ type: "thinking", thinking: "" }, { type: "text", text }] };
  };
  return { sent, client: { beta: { messages: { create } } } as unknown as Anthropic };
}
const chips = (...texts: string[]) => JSON.stringify({ chips: texts.map((text) => ({ text })) });

test("使える返事なら1回で終わる", async () => {
  const { client, sent } = fakeClaude({ text: chips("えー行く！", "店探しとく") });
  assert.deepEqual(await run(client, tasks.reply, {}), JSON.parse(chips("えー行く！", "店探しとく")));
  assert.equal(sent.length, 1);
});

test("入れ子の深い入力でも、送る量がふくらまない", async () => {
  const { client, sent } = fakeClaude({ text: chips("えー行く！", "店探しとく") });
  const body = "[".repeat(2000) + "]".repeat(2000);
  await run(client, tasks.reply, JSON.parse(body));
  assert.equal(sent[0].length, body.length);
});

test("使えない返事は、1回だけ書き直させる", async () => {
  const good = { text: chips("えー行く！", "店探しとく") };
  const bad = [
    { text: chips("了解", "行く") },
    { text: chips("行く") },
    { text: chips("行く", " ") },
    { text: "壊れた JSON" },
    { text: chips("行く", "店探しとく"), stop: "refusal" },
  ];
  for (const answer of bad) {
    const { client, sent } = fakeClaude(answer, good);
    await run(client, tasks.reply, { draft: "了解" });
    assert.equal(sent.length, 2);
    assert.match(sent[1], /前の答えは使えなかった/);
  }
  const { client } = fakeClaude(bad[0], bad[1]);
  await assert.rejects(run(client, tasks.reply, {}), UnusableOutput);
});

test("質問は3問・3択で、選択肢が重ならないものだけ通す", () => {
  const question = (...options: string[]) => ({ question: "行ける？", options });
  const ok = question("行ける", "行けない", "遅れて行ける");
  assert.equal(tasks.questions.problem({ questions: [ok, ok, ok] }), null);
  assert.notEqual(tasks.questions.problem({ questions: [ok, ok] }), null);
  assert.notEqual(tasks.questions.problem({ questions: [ok, ok, question("行ける", "行ける", "行けない")] }), null);
});
