# On the hosted runner a focus loss costs one row: re-activate, retry once, else NOT RUN and go on
- **Date:** 2026-12-11
- **Author:** Supervisor (brief HARNESSSTUCK, PO full authority 2026-11-24); recorded by Peer HARNESSSTUCK

- **Context:** Hosted live-pointer runs 48604551940, 48604573935 and 48650814885: Finder took the front during a
  dockreopen row (c08, c25). The harness waited for the copy up to `Timing.focusWaitLimit` (600 s, "nothing is
  activated"), idle-window.sh stopped the part at its own 600 s limit and then ended the whole run, so every later step
  file and the standard list were NOT RUN (25 rows lost in 48604551940). Nobody is at the runner's screen to bring the
  copy back. On the PO's Mac the copy must not be activated after a loss (TESTFOCUS, ADR
  2026-12-09-tests-never-take-the-front).
- **Decision:**
  1. `HostedRunner` (LiveCheckCore) exists only when `RUNNER_ENVIRONMENT=github-hosted`, `GITHUB_ACTIONS=true` and
     `KITE_LIVE_CHECK_HOSTED=1` all hold; its initializer is private, and `LiveRun` is the one caller of
     `HostedRunner.detect`, in classic mode only (`SourceRulesTests.onlyTheRunDetectsTheHostedRunner`).
     `scripts/live-check/hosted-pointer.sh` (which refuses outside GitHub Actions) is the one place that sets the flag.
  2. `FocusRecoveryPolicy(hosted:)`: without a runner nothing changes. With one, a focus loss during a check
     re-activates the copy (`FocusRegainer.reactivateHosted(_: HostedRunner)`, the only new activation, which cannot be
     called without that value) and the check runs again once (`Limits.hostedRowRetries`); a copy still not frontmost
     makes only that check NOT RUN with the reason, and the run goes on. Waits for the copy last
     `Timing.hostedFocusWaitLimit` (15 s), and focus losses never abort the run (`Limits.hostedMaxFocusLosses`). When the
     bounded re-activations before a check are used up, the hosted one is tried before the wait.
  3. idle-window.sh, with the same three variables: a stopped part (time limit, front-app guard) writes
     `<part>/stopped.txt` and the next parts still run; pointer-verdict.py gives its NOT RUN rows that reason. Without
     them a stop ends the whole run as before. hosted-pointer.sh sets the front-app grace to 60 s for every hosted run.
  4. `audit3/steps/harnessstuck/f01-focus-loss.steps` is a test-only step file that brings Finder to the front mid-row,
     to prove the recovery on the runner; it is not a product row and belongs in no release list.
- **Alternatives considered:** Only shortening the part limit or the focus wait: the run would still stop at the first
  stuck row. Relaunching instead of activating: a launch activation loses to Finder the same way. Reading
  `RUNNER_ENVIRONMENT` alone (as the Dock-click steps do): a variable a person's shell could carry; the extra flag set by
  hosted-pointer.sh makes the boundary explicit.
- **Consequences:** A hosted run's red rows are now per row; a row NOT RUN with "after a hosted re-activation" or
  "interrupted again after 1 resumes" names a focus problem of that row only. On the PO's Mac (idle-window.sh without
  the flag) behaviour is unchanged.
