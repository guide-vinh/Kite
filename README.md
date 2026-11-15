# Kite

Kite is a lightweight, native macOS IDE for working with Claude Code: a file tree, a fast terminal, git review and
commit, and a light code viewer/editor.

Non-goals: LSP, refactoring, a debugger, a plugin system, indexing. Kite stays small and fast.

## Requirements

- macOS 14 or later
- Xcode (Swift 6)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (the Xcode project is generated from `project.yml`)
- [SwiftFormat](https://github.com/nicklockwood/SwiftFormat) for `make lint`

## Build and run

```sh
make generate && make build && make run
```

`make test` runs every package's tests and the app's tests. `make build` and `make test` fail on any compiler
warning that is not on the reviewed allowlist.

## Install for daily use

Build a Release app:

```sh
make generate && make release-build
```

This builds `build/release/Kite.app`, checks its signature with `codesign --verify` and prints its version and build
number. Each release raises the build number in `project.yml` by one; commit that change.

Install it:

```sh
make install
```

This copies the app to `~/Applications/Kite.app` (the folder is created if missing) and prints the path. Set
`KITE_INSTALL_DIR` to install somewhere else. It refuses while Kite is running from there: quit Kite first.

First launch: open Kite from `~/Applications`. The app is signed ad hoc on your Mac, not with a Developer ID, so macOS
may refuse to open it. If it does, right-click (or Control-click) Kite in Finder and choose Open, or open System
Settings → Privacy & Security and click Open Anyway next to the message about Kite.

Update: pull the new sources, run `make generate && make release-build`, quit Kite, then run `make install`.

Not provided: a Developer ID signature, notarization, a DMG and automatic updates.

## Performance

Measured on 2026-11-02 on one machine: Apple M4 Pro, macOS 27.0.1, Xcode 27.0.

These numbers describe this one machine only. They are not a comparison with any other editor or IDE.

Each target was run 3 times as a separate `make` invocation. Every target listed here reports 3 or more samples per
invocation, so each cell shows the **min / median / max of the three invocations' medians**.

| Metric | Target | Build | How | min / median / max |
|---|---|---|---|---|
| Cold launch to first window | < 1 s | Release | `make perf-launch-release`: new process, app's own launch log line | not measured yet (see below) |
| Idle memory | — | Release | `make perf-memory`: `phys_footprint` 10 s after the repo and 1 terminal tab are open | not measured yet (see below) |
| Idle CPU | — | Release | `make perf-memory`: CPU time used over 30 s idle, as % of one core | not measured yet (see below) |
| Cold launch to first window (reference) | < 1 s | Debug | `make perf-launch` | 215 / 227 / 228 ms |
| List a 50k-entry folder | < 1 s | Debug | `make perf` | 0.581 / 0.586 / 0.660 s |
| Open a 1 MB file in the editor | < 200 ms | Debug | `make perf-editor` | 20.8 / 20.9 / 22.3 ms |
| Keystroke in a 10k-line file | — | Debug | `make perf-editor` (200 keystrokes) | 1.58 / 1.58 / 1.59 ms |
| Quick Open keystroke (worst query's median) | < 50 ms | Release | `make perf-search`: 50k files, typed queries | 1.2 / 1.2 / 1.2 ms |
| Quick Open index build + first results | — | Release | `make perf-search`: 50k files | 259.1 / 260.2 / 280.9 ms |
| File change → tree and git panel | ≤ 1 s | Debug | `make perf-fs`: real FSEvents, create / rename / delete | 283.5 / 310.3 / 317.1 ms |

The Release launch, memory and CPU rows are not filled in. These targets launch a separate bench build (`make
build-bench`: Release, bundle id renamed at build time, so the user's own Kite and its settings stay untouched). On
this machine, macOS Gatekeeper did not allow that locally built, ad-hoc signed app to launch from the scripted
session, so no measurement could be made.

### Reproduce

```sh
make perf-launch-release   # Release cold launch (bench build with its own bundle id)
make perf-memory           # Release idle memory and CPU, this repository open with 1 terminal tab
make perf-launch           # Debug cold launch
make perf                  # 50k-entry folder listing
make perf-editor           # open a 1 MB file; keystrokes in 10k lines
make perf-search           # Quick Open on 50k files (optimized build)
make perf-fs               # file-event latency to the tree and the git panel
```
