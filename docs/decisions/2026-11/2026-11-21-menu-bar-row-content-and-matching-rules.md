# Menu bar row content and matching rules (S52 D2–D4)
- **Date:** 2026-11-21
- **Author:** Supervisor (approved the Lead's plan on the PO's request); ADR form by Lead S52-2, 2026-11-24.

- **Who:** Supervisor (approved the Lead's plan on the PO's request); ADR form by Lead S52-2, 2026-11-24.
- **Context:** the row's second line, the Codex mapping and the process identity each had a privacy or reliability
  trade-off (`docs/slp/reports/S52-plan.md`).
- **Decision:**
  - **D2:** line 2 shows the tool name and the wait reason only, never assistant or question text.
  - **D3:** Codex is matched by `session_meta.cwd` and start time (no sqlite); an ambiguous match shows no context;
    Codex rows have no "waiting" state (its files do not record approval waits).
  - **D4:** the agent pid and process start time are read via libproc (start time guards pid reuse); argv stays unread.
- **Alternatives considered:** D2 the last assistant line or the pending question (more useful, but it is content);
  D3 Codex `state_5.sqlite` (needs libsqlite3 and one more file); D4 parsing argv for `--name` (argv can carry
  secrets).
- **Consequences:** a row never shows conversation text; two Codex sessions in one folder show no context; a Codex
  approval wait reads as Working or Idle, not "Needs you".
