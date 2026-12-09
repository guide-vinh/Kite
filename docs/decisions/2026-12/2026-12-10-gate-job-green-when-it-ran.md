# The hosted gate job is green when the gate ran; failures go to its artifact, and no run cancels a queued one
- **Date:** 2026-12-10
- **Author:** Peer CIGREEN, brief CIGREEN (Supervisor); PO 2026-12-10: "github actions lại fail liên tục, quá chán em rồi"

- **Context:** `2026-12-09-live-pointer-job-green-when-it-measured.md` made the live-pointer job green whenever it ran. The
  hosted gate (`.github/workflows/gate.yml`) still ended with `scripts/gate.sh`'s exit, so run 48349896575 was red for a
  failed script self-test (`make: *** [test-dist-scripts]`). Runs 48350865474 (gate) and 48345672752 (live-pointer) were
  red after ~15 minutes in the queue with the annotation "The job was not acquired by Runner of type hosted even after
  multiple attempts": GitHub gave up finding a hosted macOS runner; no workflow timeout or step cancelled them (no step
  ran). 48355711017 was cancelled by hand. Run 48342337105 (live-pointer) was red because idle-window.sh exits 3 (setup)
  on a step file named in `audit3/hosted-steps.txt` that does not exist. Both workflows had a concurrency group per ref,
  and GitHub keeps one pending run per group, so a second dispatch of one ref cancels the first while it queues.
- **Decision:**
  - `gate.yml`: the gate step runs `scripts/gate.sh`, then `scripts/gate-verdict.sh`, whose exit is the step's. It is 0
    when the gate reached its summary, also when tests or report steps failed. It writes `build/gate-result/failures.txt`
    (every BLOCKING and REPORT line that did not pass, the failed tests the blocking log names, the scripts' FAIL lines)
    and `verdict.txt`; both are in the `gate-log` artifact, and the Summary step puts them in the job summary, each
    failure as a warning. Red only when nothing could be measured: a setup step (checkout, macOS check, Xcode select,
    bootstrap) failed, the gate stopped before its summary, or its blocking step stopped in `hooks`, `generate`,
    `resolve-pins` or `build`, so no test ran (the same line as the live-pointer job's build step).
  - `scripts/gate.sh` keeps its exit, so `scripts/gate-local.sh` and `scripts/pre-push-gate.sh` still block on a failed
    test. `scripts/gate-remote.sh` passes only when the run is green and the downloaded summary's BLOCKING line has exit 0.
  - Neither `gate.yml` nor `live-pointer.yml` has a concurrency group: every dispatch or push runs. That is safe because
    each run has its own VM, checkout and artifact (`gate-log` per run, `live-pointer-<run id>`); nothing is shared.
  - `.github/workflows/requeue.yml` makes a queued run wait instead of ending red: when a gate or live-pointer run ends in
    failure and a job of it carries GitHub's "not acquired by Runner" annotation, it re-runs the run (up to
    `REQUEUE_MAX_ATTEMPTS`, 5), and the run goes back to the queue under the same id. `timeout-minutes` limits running only and stays.
  - `scripts/live-check/hosted-pointer.sh`: a step file the list names that does not exist is a test-list fault, not a
    runner fault: it gets a requested row and a `NOT RUN | A3.script | ... | no step file <path>` result, so it lands in
    `verdict.txt` and `failures.txt`; the files that exist still run, and the job stays green.
- **Alternatives considered:** a per-run concurrency group (`github.run_id`): the same effect as no group with more text.
  `continue-on-error` on the gate step: it hides a setup failure too. Asking GitHub for a longer queue wait: no setting
  exists for hosted runners.
- **Consequences:** nobody reads the gate job's colour as a test result; reports quote `failures.txt` or the summary.
  `requeue.yml` runs from the default branch only (a `workflow_run` trigger), so it acts after this lands on main; its
  decision is a script with a self-test (`scripts/test-requeue-verdict.sh`).
