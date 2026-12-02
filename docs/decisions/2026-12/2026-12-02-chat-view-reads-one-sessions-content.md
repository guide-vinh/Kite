# The Chat view reads one session's content, only while it is open
- **Date:** 2026-12-02
- **Author:** PO decision 2026-12-02; recorded by Lead CHATVIEW

- **Context:** The Chat view (CHATVIEW, design `docs/slp/plans/chatview/design.md` §8) shows a Claude Code session as a
  chat: prompts, assistant text, tool calls with their inputs and results, and images. ADR 2026-11-21 (menu bar reads
  AI session files, read-only) lists exactly that content under "Never read", so the feature cannot exist under that
  rule. The PO decided on 2026-12-02 that Kite may read a session's content for the tab whose Chat view is open.
- **Decision:**
  - Content (message text, prompts, tool inputs and results, images) is read **only** for the terminal tab whose Chat
    view is open, **only** from that session's main transcript `projects/<encoded cwd>/<sessionId>.jsonl`, and **only**
    while the view is open; closing the view or the tab stops the reader (`ChatTranscriptReading`, implemented by
    ProcessKit's `ClaudeChatTranscriptTail`).
  - Content is never logged (counts and errors only), never stored, never written anywhere, never sent. Images are
    decoded from the transcript's own base64 data on demand and kept only in a size-capped memory cache.
  - Bookkeeping records are skipped before JSON decoding and never decoded: `api-request*`, `attachment`,
    `file-history*`, `last-prompt`, `queue-operation`, `session-owner` and the like (`ClaudeChatLineType`).
    Subagent transcripts are not read in V1.
  - The menu bar / sessions facts reader is unchanged: it keeps its content-free decoder and
    `AgentSessionFactsGuardTests`. The chat decoder is a separate set of types (`ClaudeChatLine`).
  - This overrides the "Never read" part of ADR 2026-11-21 for this case only; everything else there still holds.
  - Tests and renders use invented fixtures only; no test reads the developer's `~/.claude` (CLAUDE.md §8).
- **Alternatives considered:** (a) keep the 2026-11-21 rule and show no chat: the PO asked for the feature;
  (b) read content for every running session (for previews in the menu bar): reads far more than the user looks at,
  rejected; (c) extend the facts decoder with content fields: breaks its guard test and mixes the two privacy levels,
  rejected.
- **Consequences:** CLAUDE.md §6's "no reading outside what the user opens" gains this second listed exception, tied
  to an explicit user action (opening Chat on a tab). Any new content field read later must stay inside the chat
  decoder. Watch Claude Code format changes: unknown records show as "unsupported" rows, never by reading more.
