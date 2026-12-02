# The Supervisor work log (docs/slp) is local only
- **Date:** 2026-12-02
- **Author:** PO (2026-12-02: take docs/slp out of git and fix the fixture-name ADR); recorded by Peer SLPOUT

- **Context:** `docs/slp/` (briefs, Peer reports, handoffs, reviews, `STATUS.md`) is the internal work log of the
  Supervisor-Lead-Peer loop. It holds home-folder paths, an internal app id and internal conversation, none of which
  belongs in the product repository.
- **Decision:** `docs/slp/` leaves git (`git rm -r --cached docs/slp`) and `/docs/slp/` is in `.gitignore`. The files
  stay on disk in the main checkout; the Supervisor and the Hub keep reading and writing `docs/slp/STATUS.md` locally.
  Product documentation that a script or test reads moved out first: the recording procedure is now
  `docs/recording-procedure.md` (read by `scripts/check-claude-recordings.sh`, the Makefile and `LocalClaudeError`).
  Comments, the spec and older ADRs that cite `docs/slp/...` keep those pointers as local-only history references. The
  Hub template still tells each project's Supervisor to keep `docs/slp/STATUS.md` in its own repository.
- **Alternatives considered:** rewriting history to remove `docs/slp` from every commit (rejected for now: it needs a
  force push and every clone to be replaced; out of scope); moving the log outside the repository (rejected: the
  Supervisor, the Hub and worktrees expect the path).
- **Consequences:** git history up to this commit still contains `docs/slp`. Publishing the repository would need a
  fresh repository or a history rewrite; that is a PO decision at that time. Worktrees no longer get `docs/slp`, so
  briefs and reports are read from the main checkout or the scratchpad.
