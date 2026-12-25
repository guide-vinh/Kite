# The size of the evidence on disk is checked at every merge
- **Date:** 2026-12-25
- **Author:** PO ("tạo hook check luôn đi"); limit and place chosen by the Supervisor

- **Context:** live checks leave screenshots in `docs/slp/handoff/work`, `build/evidence` and `build/hosted` (all
  gitignored). Nobody removed them after a release: about 3 GB on 2026-12-25, on a disk that was 95% full.
- **Decision:** `scripts/check-evidence-size.sh` runs after every merge and before every push of main. Over 500 MB
  (`git config kite.evidenceLimitMB`) it prints the total and the largest folders. It never deletes and never blocks.
- **Alternatives considered:** deleting automatically (evidence of a running task could go, and it cannot be brought
  back); refusing the push (a full folder would hold up a release).
- **Consequences:** whoever merges sees the warning and must clean up or ask. The text reports are not counted.
