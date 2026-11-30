# Gate runs queue per branch, and gate-remote passes only on its own run's success
- **Date:** 2026-11-30
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by the GATEFIX Peer

- **Context:** On 2026-11-30 the remote gate (ADR 2026-11-21-clean-gate-on-a-self-hosted-runner) reported wrong
  results three ways. `.github/workflows/gate.yml` used one concurrency group `gate` with `cancel-in-progress: false`;
  GitHub keeps only one pending run per group, so a newer pending gate cancelled an older pending one of another branch
  (gate/flipm run 46394449120 cancelled when gate/mainwait was pushed). `scripts/gate-remote.sh` exited 0 with an empty
  conclusion after `gh` timed out while watching (gate/testfixm, run 46382915253), and when the same commit was gated
  again it watched the old cancelled run 46394449120 instead of the new run 46400376631.
- **Decision:** `gate.yml` uses `concurrency: group: gate-${{ inputs.ref || github.ref }}`, `cancel-in-progress:
  false`. Runs of different branches sit in different groups and wait in the runner queue (one self-hosted runner runs
  one job at a time); a re-push of the same branch still replaces that branch's own pending run, and a running gate is
  never cancelled. `scripts/gate-remote.sh` lists the branch's runs of the commit before it pushes and watches only a
  run that was not there before; it waits with `gh run watch` and reads `status`/`conclusion` with `gh run view`,
  retrying gh errors up to `KITE_GATE_WATCH_TRIES` (default 30) every `KITE_GATE_WATCH_INTERVAL` seconds (default
  30); it exits 0 only on the conclusion `success`, and prints why for an empty, cancelled, timed-out or failed run.
  `scripts/test-gate-remote.sh` (`make test-ci-scripts`) covers these cases with a stub `gh`.
- **Alternatives considered:** No concurrency group at all: runs of different branches also queue on the runner, but a
  re-push of the same branch would leave its stale run queued, spending a 75-minute slot. One global group with
  `cancel-in-progress: false`: the cause of the defect. Picking the run by creation time after the push: depends on the
  local clock matching GitHub's; excluding the ids seen before the push does not.
- **Consequences:** Gates of different branches no longer cancel each other; they still run one at a time on the
  runner, so check `gh run list --limit 5` before pushing to estimate the wait. A `cancelled` conclusion now always
  means a person cancelled the run or a newer push of the same branch replaced it.
