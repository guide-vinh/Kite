# LC4: the live-check harness runs focus-safe by default
- **Date:** 2026-11-26
- **Author:** LC4 Peer (PO full authority 2026-11-24, via the Supervisor's LC4 brief).

- **Who:** LC4 Peer (PO full authority 2026-11-24, via the Supervisor's LC4 brief).
- **Context:** the LC2 night run (2026-11-25 23:59) activated the copy at every launch; 55 of 56 FAILs and 55 of 56
  `terminate()` calls came from a copy whose main thread stopped answering right after a project window opened
  (Accessibility reads came back empty, the quit Apple event was never handled). Background launches of the same
  build answered in 25 of 26 probe runs (LC3, LC4). The PO also works on this Mac while runs go on.
- **Decision:** `kite-live-check run` takes `--mode focus-safe|classic`, default focus-safe: nothing is ever
  activated; launches and relaunches do not activate the copy; read-only checks (`CheckInputNeed`, today V1.updater)
  run in the background; a check that needs input starts only while the copy is frontmost (read fresh before the
  start and before every event) and is otherwise QUEUED, "waiting for focus"; the queue is polled every 5 s for at
  most 20 min after the first pass; a locked screen pauses every check; QUEUED lines exit 2. After every FAIL the
  harness asks the copy one AX question with a 2 s timeout and, when it goes unanswered, writes a 3 s `sample` of the
  copy into the evidence folder.
- **Alternatives considered:** keep activating the copy (rejected: takes the PO's focus and is the state in which the
  copy hung); send SIGTERM instead of `terminate()` (rejected as the fix: it hides the hang instead of recording it;
  cleanup already force-quits a copy that does not answer).
- **Consequences:** an unattended run reports most checks QUEUED until a person brings the copy to the front;
  `--mode classic` keeps LC2's behaviour for attended runs. The hang itself is an open app defect until a sample of a
  hung copy names its cause (see `docs/slp/reports/LC2.md`, "Focus-safe run").
