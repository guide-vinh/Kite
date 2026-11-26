# Menu bar row design calls (S52 Peer 2, accepted by the Supervisor)
- **Date:** 2026-11-21
- **Author:** Peer 2 proposed, Supervisor accepted (S52-next, 2026-11-21); ADR form by Lead S52-2, 2026-11-24.

- **Who:** Peer 2 proposed, Supervisor accepted (S52-next, 2026-11-21); ADR form by Lead S52-2, 2026-11-24.
- **Context:** the PO's screenshot: a busy row read Idle, raw glyphs in titles, a header repeating its row.
- **Decision:** (1) an explicit idle glyph ✳ keeps a row Idle even with recent output; (2) a group header is dropped
  when its single session's name equals the project, and a thin divider then parts it from the group above;
  (3) "Running <tool>" shows only while Working; (4) rows that need the user (Needs you, Error) sort first, stably.
- **Alternatives considered:** (1) let recent output win: the echo of the user typing into Claude's prompt would read
  as Working; (2) no divider: the render showed the header-less row reading as part of the group above; (3) keep the
  last tool after the turn ends: stale and misleading.
- **Consequences:** a Claude row's state follows the tool's file first, then the glyph; Codex rows rely on output
  recency, which updates on the panel's 60 s tick.
