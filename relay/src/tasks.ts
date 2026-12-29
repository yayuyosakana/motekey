import { habitPrompt, questionsPrompt, replyPrompt } from "./prompts.ts";

export type Task = {
  prompt: string;
  /** 出力の形。Claude の出力はこの形に固定される。 */
  schema: Record<string, unknown>;
  /** 形だけでは決められない条件。だめなときは、書き直しの頼み方を返す。 */
  problem: (output: any) => string | null;
};

const text = { type: "string" };
const list = (items: object) => ({ type: "array", items });
const object = (properties: Record<string, object>) => ({
  type: "object",
  properties,
  required: Object.keys(properties),
  additionalProperties: false,
});

const forbidden = /了解|任せる|どっちでもいい|の件|パートナー|「|\bOK\b/i;
const isBlank = (value: string) => value.trim() === "";

export const tasks: Record<string, Task> = {
  questions: {
    prompt: questionsPrompt,
    schema: object({ questions: list(object({ question: text, options: list(text) })) }),
    problem: ({ questions }: { questions: { question: string; options: string[] }[] }) =>
      questions.length === 3 &&
      questions.every(
        ({ question, options }) =>
          !isBlank(question) &&
          options.length === 3 &&
          new Set(options).size === 3 &&
          !options.some(isBlank),
      )
        ? null
        : "質問は必ず3件、選択肢はそれぞれ違うものを必ず3つにする。",
  },
  reply: {
    prompt: replyPrompt,
    schema: object({ chips: list(object({ text })) }),
    problem: ({ chips }: { chips: { text: string }[] }) =>
      chips.length >= 2 &&
      chips.length <= 5 &&
      !chips.some(({ text }) => isBlank(text) || forbidden.test(text))
        ? null
        : "返信は2〜5件にし、「使わない言葉」を使わない。",
  },
  habit: {
    prompt: habitPrompt,
    schema: object({
      tone_profile: object({
        summary: text,
        rules: list(text),
        details: object({
          ending_patterns: text,
          emoji_usage: text,
          empathy_style: text,
          suggestion_style: text,
          message_length: text,
          colloquial_style: text,
        }),
      }),
    }),
    problem: ({ tone_profile }: { tone_profile: { summary: string } }) =>
      isBlank(tone_profile.summary) ? "`summary` を必ず書く。" : null,
  },
};
