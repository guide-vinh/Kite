# A script judges whether a handed-over task meets the checklist
- **Date:** 2026-12-09
- **Author:** Supervisor (brief HANDOVER, PO request of 2026-12-09); details and record by the Peer

- **Context:** The PO asked for a checklist and a script that runs when a task is handed over, because defects were found
  only when somebody happened to look. That week a hand-over passed its gate and its own hosted rows but never ran the
  standard list, whose row `IW.chatdrop` later showed that the wrong file went to Chat.
- **Decision:** `docs/process/handover-checklist.md` holds 32 requirements. `scripts/handover-check.sh` judges 24 itself and
  checks the hand-back's answers to the other 8.
  - A missing answer, an unreadable run and a rule that breaks are FAIL.
  - Results are read at their source: `results.txt` of each run, the gate record, the transcript, the diff.
  - The Peer can write N/A with a reason for a few ids. Only the brief, which the Supervisor writes, can accept a FAIL.
  - `scripts/pre-push-gate.sh` also asks `scripts/handover-record.py` whether every new commit on main is covered. Docs-only
    commits, release commits and plain merges are recognised by their diff, never by their message.
- **Alternatives considered:**
  - Reading the hand-back's own numbers: rejected, a hand-back of that week had counted its runs wrongly.
  - A record for the pushed tip only: rejected, commits under it would reach main unjudged.
  - SwiftLint for the code rules: rejected, a new tool, and it judges whole files, not what a branch adds.
  - Failing old debt: rejected, every task would have to repair files it only touches.
- **Consequences:** A hand-over needs the gate first, so the final check is the Supervisor's; a Peer's own run shows H14 as
  FAIL until then. A UI task always needs the standard list on its last app code. The script cannot tell whether an answer
  is true, whether a run was left out, or whether a check looks at the right thing.
