# The blocking gate runs locally on the dev Mac (scripts/gate-local.sh); a push of main needs its passing record
- **Date:** 2026-12-03
- **Author:** PO ("sửa thành script gate chạy local ở máy này trước khi push lên"), brief GATELOCAL; recorded by the
  GATELOCAL Peer

- **Context:** The first gate on GitHub-hosted macOS (run 47027645177) failed on environment differences, not on Kite:
  the test host's `/usr/bin/git` (xcrun shim) used the image's default Xcode 27.1 while the tests ran under 27.2
  (exit 72, a DVTFoundation symbol mismatch), and pixel, contrast and terminal-column tests differ on the VM's display.
  The PO chose to gate on this Mac before pushing instead. Replaces the blocking role of
  `2026-12-02-the-gate-runs-on-github-hosted-macos.md`; what blocks and what only reports is unchanged
  (`scripts/gate.sh`, DECISIONS 2026-11-21).
- **Decision:** `scripts/gate-local.sh <ref> [<log-dir>]` resolves the ref, adds a clean detached worktree of the
  commit at `build/gate-local/<sha>` (the main checkout's build folder, shared by all worktrees), takes a heavy slot
  (`build/heavy.lock` or `build/heavy.lock.2`, mkdir + `owner`, waiting while both are taken), runs that commit's
  `scripts/gate.sh` in a new session without a terminal (as the workflow did), tees `gate.log`, writes the record
  `build/gate-results/<sha>.txt` (sha, ref, date, exit, log, summary block) and removes the worktree and its
  DerivedData. `scripts/pre-push-gate.sh` refuses a push that moves `refs/heads/main` to a sha without a record
  with `exit: 0`; other refs and deletions pass. It runs from the tracked `scripts/git-hooks/pre-push` (the repo's
  hooks live in `core.hooksPath`, so a file in `.git/hooks` would never run), which does nothing until
  `make install-gate-hook` sets `git config kite.gateHook true`; never automatic. One-push bypass: git's own
  `git push --no-verify`. `.github/workflows/gate.yml` stays, `workflow_dispatch` only, marked optional.
  Tests: `scripts/test-gate-local.sh` in `make test-ci-scripts`.
- **Alternatives considered:** Fix the hosted runner (pass `TEST_RUNNER_DEVELOPER_DIR`, switch the VM display to a
  2x mode): possible, not proven, and the PO preferred the local gate. An untracked `.git/hooks/pre-push`: ignored
  while `core.hooksPath` is set. A custom bypass variable: git's `--no-verify` already exists.
- **Consequences:** Gating needs this Mac and a free heavy slot; agents run `scripts/gate-local.sh <their head>` and
  report the record path, no `gate/*` pushes. The guard only sees pushes made from a checkout whose
  `scripts/git-hooks/pre-push` has the wrapper (main from now on). `scripts/gate-remote.sh` waits for a push-triggered
  run, so with the push trigger gone it no longer finds one; a hosted run is now started by hand
  (`gh workflow run gate.yml -f ref=<ref>`). Records under `build/gate-results` are local and git-ignored.
