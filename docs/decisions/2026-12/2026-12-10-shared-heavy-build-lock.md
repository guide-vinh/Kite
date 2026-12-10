# One heavy-build lock shared with the other project on this Mac
- **Date:** 2026-12-10
- **Author:** Supervisor, brief HEAVYLOCK (agreed with the other project's lead for the PO's Mac); recorded by Peer HEAVYLOCK

- **Context:** Kite and the other project on the PO's Mac ran heavy steps at the same time; the overlap made FSEvents
  tests fail Kite gates today. Kite's own slots (`<build>/heavy.lock`, `heavy.lock.2`) only keep Kite's runs apart.
- **Decision:**
  - One lock for both projects: the directory `$HOME/.cache/heavy-build.lock` (`HEAVY_LOCK_PATH` overrides it).
    `mkdir` succeeding takes it; `<lock>/owner` holds one line `<project> <pid> <ISO 8601 UTC start> <what>`; release is
    removing the directory in an EXIT trap, only while the owner line is ours. A waiter polls every 30 s and gives up
    after 90 min with a clear message, exit 75, nothing run. Stale: the owner pid is gone and the owner file (or the bare
    directory) is older than 2 min; a waiter then removes it (moved aside first, only while the owner line is the one it
    judged stale) and logs it. The other project implements the same protocol.
  - `scripts/heavy-lock.sh run "<what>" -- <command...>` (also `take`, `release`, `status`) implements it for Kite. It
    exports `HEAVY_LOCK_HELD=<lock>`; a nested `run` on the same lock runs at once, so make inside a gate does not wait for
    its own gate. `KITE_HEAVY_LOCK=0` runs without the lock.
  - `scripts/gate-local.sh` runs itself again under the lock for the whole gate (worktree, gate, record). Inside it only
    `<build>/heavy.lock` is a Kite slot (the shared lock already keeps every other heavy run out); with
    `KITE_HEAVY_LOCK=0` both slots stay.
  - `make build` and `make test` run again under the lock, prerequisites included, unless `HEAVY_LOCK_HELD` is set or
    `KITE_HEAVY_LOCK=0`.
  - Self-test `scripts/test-heavy-lock.sh` (in `make test-ci-scripts`) on a temp lock path: take/release, wait, timeout,
    stale takeover, a young lock of a gone pid kept, a live owner never removed, nesting, the switch off.
    `scripts/test-gate-local.sh` also uses a temp lock path.
- **Alternatives considered:** `flock(1)`: not on macOS by default, and the other project needs the same primitive from
  its own tooling; `mkdir` is atomic on APFS and readable by both. Locking each make recipe line: the other project could
  slip in between the build and the test steps. A pid-only stale rule: a lock just taken (owner line not yet written)
  would look stale; the 2 min age prevents that.
- **Consequences:** Kite's heavy runs wait for the other project's (up to 90 min, then exit 75). The live-check scripts
  (`scripts/live-check/*-window.sh`) still take only `<build>/heavy.lock`; moving them to the shared lock is outside
  this brief. The hosted gate takes the lock on the runner, where nothing else holds it.
