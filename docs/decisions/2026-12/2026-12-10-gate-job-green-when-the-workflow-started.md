# The gate and live-pointer jobs are green whenever the workflow started; a step that cannot run is "not run"
- **Date:** 2026-12-10
- **Author:** Supervisor, brief CIGREEN2 (PO 2026-12-10: "github actions lại fail"); recorded by Peer CIGREEN2

- **Context:** `2026-12-10-gate-job-green-when-it-ran.md` made the gate job green when the gate ran, but kept it red
  when nothing could be measured. Run 48441184115 (gate, a Peer's probe ref) was red at the gate step with
  `xcodebuild: error: Could not resolve package dependencies` before any test ran. The PO wants no red run. This
  supersedes the "red only when nothing could be measured" parts of that ADR and of
  `2026-12-09-live-pointer-job-green-when-it-measured.md`; everything else in them stays.
- **Decision:**
  - `gate.yml` and `live-pointer.yml` are green whenever the workflow could start. Network-bound setup is retried:
    `actions/checkout` in three steps with a pause between them (`RETRY_PAUSE_SECONDS`, 30), and the package resolve
    (`make generate`, then `make resolve-pins`) through the new `scripts/ci-retry.sh` (`RETRY_ATTEMPTS`, 3).
  - A setup step that still cannot run (checkout, macOS check, Xcode select, bootstrap, tools, generate, resolve,
    build, harness, the live checks' setup exit 3) writes `KITE_NOT_RUN=<step>: <reason>` to `$GITHUB_ENV` and ends
    with exit 0 through a `not_run` helper; an EXIT trap turns an unexpected failure into the same record. Every later
    step is skipped (`if: env.KITE_NOT_RUN == ''`). The resolve, build, gate and checks steps also have their own time
    limit with `continue-on-error`, so a stopped step does not end the job red.
  - A new `Verdict` step (always) writes `not run: <step>: <reason>` as the first line of `failures.txt` and a
    `verdict: not run: ...` line in `verdict.txt` (gate: `build/gate-result/`; live-pointer: the evidence folder), via
    `scripts/gate-verdict.sh --not-run`, or inline when there was no checkout. The Summary step shows it as a
    `::warning::`; the artifact upload always runs and carries what the job has.
  - `scripts/gate-verdict.sh` exits 0 whenever it wrote its files: no summary, or a blocking step stopped in hooks,
    generate, resolve-pins or build, is `not run: <stage>: ...` instead of red.
  - `requeue.yml` is never red: its checkout has `continue-on-error`, `requeue-run.sh` failures become a warning.
  - Unchanged and still strict: `scripts/gate.sh`'s exit, `scripts/gate-local.sh`, `scripts/pre-push-gate.sh`
    (pre-push hook) and `make release`. `scripts/gate-remote.sh` still passes only on a passing BLOCKING line.
    `scripts/handover-check.sh` reads rows, never the colour: a not-run live-pointer run has no rows and never counts.
- **Alternatives considered:** `continue-on-error` on every step alone: later steps would still run after a failed setup
  and each failure shows as an error annotation. A job-level retry of the whole run: costs a full macOS VM per attempt
  and needs the default-branch `requeue.yml`. Leaving setup failures red (the previous ADR): the PO rejected it.
- **Consequences:** the job colour says only that the workflow started; readers quote `failures.txt` or the summary,
  and a `not run:` line there means nothing was measured. A job-level `timeout-minutes` overrun or a runner that never
  came can still end a run red or cancelled; the second is re-run by `requeue.yml`.
