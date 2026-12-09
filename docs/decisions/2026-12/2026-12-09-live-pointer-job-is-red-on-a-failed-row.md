# The live-pointer job is red when a row fails or a requested row did not run
- **Superseded** the same day by 2026-12-09-live-pointer-job-green-when-it-measured.md (the colour rule only).
- **Date:** 2026-12-09
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by the DEFECTS0116 Peer

- **Context:** Since the amendment of 2026-12-05 in `2026-12-05-hosted-real-pointer-checks.md` the job ended green
  whenever the harness could run its checks. Runs with FAIL rows looked passed, and a NOT RUN row did not even change the
  harness's exit status (`RunSummary.exitStatus` is 0 for an ordinary NOT RUN). Results had to be read from the artifact.
- **Decision:** This replaces that amendment; the rest of the 2026-12-05 record stays.
  - The job is red when any row is FAIL, when a requested row is NOT RUN, or when the harness stopped or could not start.
    PERSON rows do not count.
  - `idle-window.sh` and `audit3/hosted-a3.sh` write `requested.txt` (every row the run owes) before the first check.
    `scripts/live-check/pointer-verdict.py` compares it with the parts' `results.txt`: a requested row without a result
    is NOT RUN, so a part that never started cannot disappear. `hosted-pointer.sh` ends with its exit status and the
    workflow step is that one call.
  - Step files are named by their path below `audit3/steps` (`attention/h1-split`), in the summary and in the evidence
    folders. Two step files of the same file name no longer write into one folder.
  - No row is excluded, tolerated or retried. `attention/h1-split` (board click within 100 ms) fails on GitHub's runners
    and shows as a failure.
  - Summary, annotations (`::error::`) and the evidence upload run on red too.
  - The job still blocks nothing: no branch protection, gate or release script depends on it.
- **Alternatives considered:**
  - Keep it green and read the artifact: rejected, a failed row was easy to miss.
  - A list of known failures that stay green: rejected, such a list hides the next real failure of the same row.
- **Consequences:** Red runs send e-mail again, the reason for the old amendment. A run that includes
  `attention/h1-split` is red until that row meets its budget there. `scripts/test-pointer-verdict.sh` (part of
  `make test`) checks the decision with fixture results.
