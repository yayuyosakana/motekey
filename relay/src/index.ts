import { makeClient, run } from "./claude.ts";
import { type Env, handle } from "./handler.ts";

export default {
  fetch(request: Request, env: Env): Promise<Response> {
    return handle(request, env, (task, input) => run(makeClient(env.ANTHROPIC_API_KEY), task, input));
  },
};
