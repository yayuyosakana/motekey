# AGENTS.md

## Source Of Truth

1. `requirements.md` — what the app does
2. `docs/architecture.md` — how the parts fit together and why
3. `docs/reply-design.md` — how questions and replies should read
4. the code

If they conflict, prefer the lower number. Do not silently invent product behavior; align the docs or report the gap.
Do not describe code in docs beyond what the files above already cover.

## Confirmed Product Decisions

- The partner's message is pasted or typed. There is no screen recording or image analysis.
- Text already in the compose field when `mote+AI` is pressed is the draft, i.e. what the user wants to say.
- 3 questions with 3 options each, generated in one request, no branching.
- Tapping a reply inserts it. The first one replaces the draft; order equals tap order. No reorder UI, no send button.
- The AI screens sit above the keyboard. Closing them discards everything in progress.
- Failures are shown as failures. Never fall back to canned replies.
- The app never contains an AI provider key. All AI calls go through `relay/`.

## Checks

```bash
swift test
cd relay && npm run check && npm test
xcodegen generate   # after changing project.yml or adding files
```

`swift test` does not cover `KeyboardExtension/UI`, `HostApp/Views` or `Vendor/`; build the `MoteKeyHostApp` scheme for those.

## Git Commit Policy

- Agents may commit freely without asking the user for confirmation before each commit.
- Always include a meaningful commit message that describes the change.
- Use conventional commit prefixes: `feat:`, `fix:`, `docs:`, `chore:`, `refactor:`, `test:`, etc.
- Commit early and often — small, focused commits are preferred over large batches.
- Do not push to remote unless explicitly asked.
- One commit can cover a large, coherent chunk of work — don't artificially split small related changes.

## Constraints

- Keyboard extensions have limited height and roughly 50 MB of memory. No modal flows inside the keyboard.
- Read and write the compose field only through `AzooKeyComposeProxy`. Bypassing azooKey desynchronizes its conversion state.
- Keep changes to `Vendor/azooKey` small and listed in its README.
- `Config/Secrets.xcconfig` and API keys are never committed or printed.
- Do not log message contents, in the app or in the relay.

## Parallel Work

These areas can be changed independently:

1. Host app: `App/`, `HostApp/`
2. AI flow: `KeyboardExtension/`, `Shared/`
3. Prompts and relay: `relay/`
4. Keyboard itself: `Vendor/azooKey/`

`KeyboardExtension/Services/RelayInput.swift` and `relay/src/` must agree on field names.
