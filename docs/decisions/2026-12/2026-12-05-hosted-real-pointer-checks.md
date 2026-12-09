# The real-pointer live checks also run on a GitHub-hosted runner, report-only
- **Date:** 2026-12-05
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by the HOSTEDPTR Peer

- **Context:** The live checks that need a real pointer, real keys or a frontmost copy (`DT.pointer`, terminal rows
  `C D I L M N L2.term.keys`, `IW.cycle IW.edit IW.ctx IW.term`) ran only in `scripts/live-check/idle-window.sh`,
  inside an idle window on the PO's Mac, so a release waited for that Mac to sit untouched ("no ship unchecked
  pointer", 2026-12-04). The hosted pointer probe (2026-12-05, internal report) measured that the GitHub-hosted
  `xcode-27` image has a console GUI session (user `runner`, one 1024×768 display at scale 1), delivers real CGEvents
  from one process into another (move, hover, click, keys, an AppKit drag session) and captures the screen, with
  Accessibility, PostEvent and ScreenCapture already granted to `/bin/bash`.
- **Decision:**
  - `.github/workflows/live-pointer.yml` (runner `xcode-27`, Xcode 27.2 selected as in `gate.yml`; triggers
    `workflow_dispatch` and `push` to `gate/live-pointer*`) builds the Debug app and the harness and runs
    `scripts/live-check/hosted-pointer.sh`, which calls `idle-window.sh` with the PO-idle guards off (no touch watch,
    a 1 s idle wait) and keeps its per-part time limits, front-app and screen-lock guards. It refuses to run anywhere
    but a GitHub-hosted Actions runner.
  - **Report-only.** No branch protection, gate or release script depends on it ("gate build+test only", 2026-11-21
    and 2026-12-03). A release reads its result like any live-check evidence.
  - **Amended 2026-12-05 (Supervisor, integ21):** the job concludes success whenever the checks ran, even when some
    failed: the per-check table goes to the run's step summary and every FAIL or NOT RUN row becomes a `::warning::`
    annotation. The job fails only when the harness could not run its checks (build failed, `hosted-pointer.sh` exit
    2 stopped or 3 setup). Reason: a red run e-mailed the PO for every check result of a report-only job. **Replaced 2026-12-09** by `2026-12-09-live-pointer-job-is-red-on-a-failed-row.md`: the
    job is red when a row is FAIL or a requested row is NOT RUN.
  - **The PO-idle window is kept as the fallback**: `idle-window.sh` stays unchanged for runs on the dev Mac, for when
    the hosted image or the hosted queue is unavailable, and for questions the runner cannot answer (Retina scale 2,
    larger or several displays, trackpad gestures).
  - **Artifacts are public** (public repository): the uploaded evidence (`results.md`, `results.txt`, per-check window
    PNGs, harness logs, the dragtabs trace, `summary.txt`, a full-screen capture of the runner's own desktop only when
    a check failed) holds fixture content only. Fixtures are made on the runner by the harness with invented names;
    the agent CLIs are the harness's stub scripts, no claude or codex CLI is installed; the script removes any text
    file that names a home folder other than the runner user's. No secrets are used by the workflow. Retention 14 days.
- **Alternatives considered:**
  - Blocking job: rejected for now; the hosted timing on shared hosts is not yet proven stable over many runs, and the
    rule keeps the blocking gate to build and machine-independent tests.
  - XCUITest instead of the harness: rejected; the probe's XCUITest drag failed twice, and the harness already posts
    real CGEvents the runner accepts.
  - A local VM on the dev Mac: rejected; disk cost and setup, and the hosted runner needs neither.
- **Runner adaptations (proving runs 47366120484, 47370449177, 47372839078, 47375460441):** the runner account's
  shell is bash 3.2 and LaunchServices ignores `launchctl setenv SHELL`, so the harness launches the copy with
  `SHELL=/bin/zsh` when `KITE_LIVE_CHECK_COPY_SHELL` is set (`CopyShellOverride`), and the script writes a short zsh
  prompt (the runner's long host name wrapped typed commands). Since integ21 (AUDIT3's fixture shell, `CopyShellGuard`)
  every launch of the copy runs the system zsh with the harness's own ZDOTDIR, so `CopyShellOverride` was removed and
  the short prompt goes into the fixture's `.zshrc` when `KITE_LIVE_CHECK_COPY_PROMPT` is set. At 1024 pt the sidebar is already at its widest
  allowed width, so `DT.pointer` drags the divider 20 pt left and back instead of 40 pt right; a window that reaches
  the Dock is made shorter before the window-move drag. Run 47375460441: 9 of 12 pass; `I`, `IW.edit` and `IW.ctx`
  failed the same way in all four runs and are reported for triage, not adapted away.
- **Consequences:** Agents can prove pointer and key behaviour by pushing a `gate/live-pointer*` branch without the
  PO's Mac. The runner's 1024×768 display is smaller than Kite's default window (1100×720); AppKit fits the window to
  the screen, so layouts are checked at that size, not the PO's. Making the job blocking needs a run history without
  flakes and a new decision. If a future image drops the TCC grants or the console session, the job fails at its
  start (`who` has no console, or the harness reports no Accessibility) instead of skipping.
