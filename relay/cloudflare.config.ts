import { bindings, defineConfig } from "cf/config";
import * as entrypoint from "./src/index.ts" with { type: "cf-worker" };

export default defineConfig({
  worker: {
    name: "motekey-relay",
    entrypoint,
    compatibilityDate: "2026-12-01",
    workersDev: true,
    env: {
      ANTHROPIC_API_KEY: bindings.secret(),
      RELAY_TOKEN: bindings.secret(),
      // 1回の利用で質問と返信の2回呼ぶ。1人あたり1分に10回分。
      PER_CLIENT: bindings.rateLimit({ namespace: "7301", simple: { limit: 20, period: 60 } }),
      // 合言葉が漏れたときの歯止め。数えるのは Cloudflare の拠点ごとなので、おおよその上限。
      TOTAL: bindings.rateLimit({ namespace: "7302", simple: { limit: 60, period: 60 } }),
    },
  },
});
