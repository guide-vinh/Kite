# Menu bar reads AI session files, read-only (S52 D1)
- **Date:** 2026-11-21
- **Author:** Supervisor (approved the Lead's plan on the PO's request); ADR form by Lead S52-2, 2026-11-24.

- **Who:** Supervisor (approved the Lead's plan on the PO's request); ADR form by Lead S52-2, 2026-11-24.
- **Context:** PO, 2026-11-21: the menu bar lacks a lot of information, such as how much context has been used. Context used, model and the real state
  (working / waiting for you / idle / error) exist only in the AI tool's own local files; FR-TERM-84 said no file of
  the AI tool is read. Research: `docs/slp/reports/S52-plan.md`.
- **Decision (local files only, no network, read-only, off the main thread):**
  - Claude Code, config dir `CLAUDE_CONFIG_DIR` else `~/.claude` (resolved at runtime): `sessions/<pid>.json`, the
    fields `sessionId cwd startedAt status waitingFor statusUpdatedAt` only;
  - the session transcript `projects/<encoded cwd>/<sessionId>.jsonl`, the tail only (capped by `Limits`), per line only
    `type subtype isSidechain timestamp message.model message.stop_reason message.usage.* isApiErrorMessage` and a
    tool_use block's `name`;
  - `cache/model-catalog/*.json`, `max_input_tokens` per model id (unknown model → tokens without a percentage);
  - Codex, `CODEX_HOME` else `~/.codex`: rollout tail, `token_count.info`, `turn_context.model`, `session_meta.cwd`,
    event types.
  **Never read:** message text, prompts, tool inputs and results, `.key` files, `last-prompt`, `file-history-*`,
  api-request blobs, `auth.json`, env, subagent transcripts. **Never logged:** any value read (counts and errors only).
  **Never written:** anything under those directories. A guard test checks the decoder has no content fields.
  Context window: from the catalog, never guessed.
- **Alternatives considered:** (a) keep FR-TERM-84 as it was and infer state from OSC 9;4, title glyph and output only:
  no context or model, and the PO's "Idle on a busy row" stays possible; (b) read the whole transcript: files reach
  313 MB, too slow and reads content; (c) a hardcoded model → window table: goes stale, guesses.
- **Consequences:** CLAUDE.md §6's "no reading outside what the user opens" gains this listed exception; the rows show
  context, model and the tool's own state; under tests and renders the composition root uses
  `NoAgentSessionFactsReader`, so no test reads the developer's files (§8). Spec: FR-TERM-84 amended; FR-TERM-89 is the
  reader.
