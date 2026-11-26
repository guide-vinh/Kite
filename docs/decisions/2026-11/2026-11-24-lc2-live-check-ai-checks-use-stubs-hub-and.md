# LC2: live-check AI checks use stubs; hub and session-facts checks are NOT RUN by definition
- **Date:** 2026-11-24
- **Author:** LC2 Lead (PO full authority 2026-11-24 via the Supervisor).

- **Who:** LC2 Lead (PO full authority 2026-11-24 via the Supervisor).
- **Context:** LC2 must verify AI sessions, FR-TERM-88/89/90 live without network and without touching the PO's real
  `~/Documents`, `~/.claude`, `~/.codex`. The app resolves Documents with `FileManager` (ignores HOME, proven by a
  child process) and the tools' session folders from the login-shell environment of the account.
- **Decision:** the harness drives builtin-only `claude`/`codex` stubs (also for `V1.claude` and `43.1`); network watch
  samples the copy's whole process tree. `L2.ai.facts`, `L2.hub.default`, `L2.hub.notice` are NOT RUN by definition;
  `L2.ai.inactive` is a manual part. `L2.ai.codexPill` judges the pill glyph by pixels (AX exposes only the label).
  Evidence goes to `build/evidence/LC2/<stamp>/` (`--round LC1` keeps the old folder).
- **Alternatives considered:** writing pid files into the real `~/.claude` (rejected: PO data); a debug Documents
  override in the app (rejected for LC2: app change outside scope; candidate for a later step).
- **Consequences:** FR-TERM-90 and the FR-TERM-89 facts stay covered by unit tests only until the app gets a test
  override; the live run needs a fresh `make release-build` (build/release/Kite.app is build 3, Nov 10).
