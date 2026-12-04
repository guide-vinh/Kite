# Decision records

One decision per file, in two forms. Both are listed, newest first, by `make decisions` (date, title, path).

- **Dated decisions (since 2026-11-26, and the 162 entries moved from the old `../DECISIONS.md` log):**
  `YYYY-MM/YYYY-MM-DD-<slug>.md`, in a folder per month. Every product, design and process decision gets one:
  date, author, context, decision, alternatives considered, consequences.
- **Numbered ADRs (0001–0040, 2026-10-28 to 2026-11-08):** `NNNN-<slug>.md`, longer records with evidence and
  references. They keep their names because code and docs refer to them; the index below lists them.

`../DECISIONS.md` is a static pointer page. Never add an entry to it: `make test` fails on a `## YYYY-` heading there.

## Add a dated decision
1. Copy [`template.md`](template.md) to `<YYYY-MM>/<YYYY-MM-DD>-<slug>.md` (make the month folder if it is new). The
   slug is short, ASCII and kebab-case, taken from the title. If the name is taken, add `-2`.
2. Fill the title, `Date` (the same date as the file name), `Author` and every section. Commit it with the change.

`make test` (`scripts/test-decisions.sh`) checks that each file name matches its `Date:` line and sits in its month
folder.

## Find one
- `make decisions`, or `make decisions | grep -i sparkle`
- `ls 2026-11/`, `ls 2026-11/2026-11-2*`
- `grep -ril 'full authority' .`

## When to write a numbered ADR instead
- A choice that is hard to reverse or that later steps must follow (structure, dependencies, build gates, process),
  and that needs its evidence and rejected alternatives written out at length.
- A deviation from `CLAUDE.md` or from an approved plan.

Small, local design choices stay in the step's brief, report or review.

## How to write a numbered ADR
1. Copy [`0000-template.md`](0000-template.md) to `NNNN-<short-kebab-title>.md` (next free number, 4 digits).
2. Fill every section. Only write what a source records: a dated decision, a brief/report/review, the code or the
   git log. If no alternative is recorded, write "None recorded." or mark an obvious one "(not recorded in sources)".
3. Add a row to the index below, and link the ADR from the dated decision it explains.

## Status values
- **Proposed** — under discussion or work in progress; not binding yet.
- **Accepted** — binding.
- **Superseded by NNNN** — replaced; keep the file, do not rewrite it.
- **Deprecated** — no longer applies, nothing replaces it.

## How to supersede
- Write a new ADR. In its Context, link the old one and say what changed.
- In the old ADR, change only the Status line to `Superseded by NNNN` (link to the new file). Leave the rest as is.
- Update both rows in the index.

## Index
| # | Title | Status | Date |
|---|---|---|---|
| [0001](0001-app-target-and-local-packages.md) | App target plus local Swift packages, one-way dependencies | Accepted | 2026-10-28 |
| [0002](0002-swiftterm-pinned-by-commit.md) | SwiftTerm v1.19.0 pinned by commit SHA, reviewed plugin, `make audit` | Superseded by [2026-12-04-remove-swiftterm](2026-12/2026-12-04-remove-swiftterm.md) | 2026-10-28 |
| [0003](0003-lock-enforcement-verify-pins.md) | Lock enforcement with `verify-pins` | Accepted | 2026-10-28 |
| [0004](0004-slp-working-model.md) | Supervisor–Lead–Peer working model and handoff files | Accepted | 2026-10-28 (authority 2026-10-29) |
| [0005](0005-zero-warning-gate.md) | Zero-warning gate with an exact allowlist, fail closed | Accepted | 2026-10-29 |
| [0006](0006-conventional-commits-hook.md) | Conventional Commits commit-msg hook | Accepted | 2026-10-29 |
| [0007](0007-login-shell-environment.md) | Login-shell environment captured once at startup | Accepted | 2026-10-29 |
| [0008](0008-build-failure-propagation-make-381.md) | Build failure propagation under GNU Make 3.81 | Accepted | 2026-10-29 |
| [0009](0009-process-runner-stdin.md) | `ProcessRunner` standard input for `check-ignore --stdin` | Accepted | 2026-10-29 |
| [0010](0010-git-cli-integration.md) | Git through the CLI: porcelain v2 `-z`, no stderr, clean env | Accepted | 2026-10-29 |
| [0011](0011-filesystemkit-listing-and-watcher.md) | Lazy listing and debounced FSEvents watcher | Accepted | 2026-10-29 |
| [0012](0012-terminal-session-view-anyobject.md) | `TerminalSession.view` as `AnyObject` | Accepted | 2026-10-29 |
| [0013](0013-terminal-escape-sequence-security.md) | Terminal security: OSC 52 and title reports | Accepted | 2026-10-29 |
| [0014](0014-hosted-app-test-isolation.md) | Test isolation of the hosted app | Accepted | 2026-10-29 |
| [0015](0015-app-icon-prompt-kite.md) | App icon: Prompt Kite without tail | Accepted | 2026-10-29 |
| [0016](0016-ui-redesign-via-pen.md) | UI redesign in pen.app (Proposed) | Proposed | 2026-10-29 |
| [0017](0017-typed-settings.md) | Typed Settings with one source of defaults | Accepted | 2026-10-29 |
| [0018](0018-terminal-session-lifecycle.md) | Terminal session lifecycle and ⌘W / ⌘T focus routing | Accepted | 2026-10-29 |
| [0019](0019-string-catalogs.md) | String catalogs per kit and per step | Accepted | 2026-10-29 |
| [0020](0020-terminal-environment.md) | Terminal environment | Accepted | 2026-10-29 |
| [0021](0021-logging-policy.md) | Logging policy | Accepted | 2026-10-28 |
| [0022](0022-file-info-service-in-corekit.md) | File info service in CoreKit / FileSystemKit | Accepted | 2026-10-30 |
| [0023](0023-multi-window-per-project.md) | One window per project (multi-window) | Accepted | 2026-10-30 |
| [0024](0024-themes-as-namespaced-asset-colors.md) | Themes as namespaced asset-catalog colours | Accepted | 2026-10-30 |
| [0025](0025-text-file-service.md) | Text file service in CoreKit / FileSystemKit | Accepted | 2026-10-30 |
| [0026](0026-editor-tabs.md) | Editor tabs: one `EditorViewModel` per tab, preview model, per-project restore | Accepted (pending Supervisor review) | 2026-10-30 |
| [0027](0027-search.md) | Search: Quick Open index, git grep vs walk, ⌘P over Print, overlay card, sidebar segment | Accepted (pending Supervisor review) | 2026-10-30 |
| [0028](0028-adjustable-font-size.md) | Adjustable font size: code font zoom, separate editor size, sidebar text size | Accepted (pending Supervisor review) | 2026-10-30 |
| [0029](0029-editor-syntax-tokens-and-surface-hierarchy.md) | Editor syntax tokens (decoupled from ANSI) and the direction-A surface hierarchy | Accepted (pending Supervisor review) | 2026-11-02 |
| [0030](0030-keymap-presets.md) | Keymap presets: JetBrains (macOS) default, Kite classic, one registry | Accepted (pending Supervisor review) | 2026-11-02 |
| [0031](0031-own-terminal-emulator.md) | Own terminal emulator (PTY, VT parser, screen, AppKit renderer) replacing SwiftTerm | Proposed | 2026-11-04 |
| [0032](0032-terminal-clipboard-links-titles-hardening.md) | Terminal hardening: no OSC 52 clipboard, ⌘-click http(s) links, sanitized titles (amends 0013) | Accepted (pending Supervisor review) | 2026-11-04 |
| [0033](0033-tool-windows.md) | Tool windows: shown, hidden and focused by their keys; Esc to the editor; one hidden-alias mechanism (revised C2: Search is a popup) | Accepted (pending Supervisor review) | 2026-11-04 |
| [0034](0034-search-everywhere.md) | Search Everywhere: one card with tabs; double-⇧ through the app's one (observe-only) event monitor; Find in Files popup (C2) | Accepted (pending Supervisor review) | 2026-11-05 |
| [0035](0035-floating-glass-shell-and-own-split-view.md) | Floating Glass: one glass shell, floating panels, chips and cards; Kite's own workspace split view replaces NavigationSplitView | Accepted (pending Supervisor review) | 2026-11-05 |
| [0036](0036-ui-text-size.md) | UI text size: one setting (Small / Medium / Large / Extra Large), one scale through the token layer; composes with the sidebar text size | Accepted (pending Supervisor review) | 2026-11-06 |
| [0037](0037-anchored-popup-card.md) | Anchored popup card: `QuickOpenCard` placement, a window-frame probe across the sidebar's hosting view, one field for every card | Accepted (pending Supervisor review) | 2026-11-06 |
| [0038](0038-project-quick-switcher.md) | Project quick switcher (⌃⌘P): one app-wide model shown per window, in-memory activation order, data seam for rail step B, ⌘⌫ guarded twice | Accepted (pending Supervisor review) | 2026-11-06 |
| [0039](0039-diff-tabs.md) | Diff tabs: an `EditorTab` with a diff, one tab bar and preview slot, not persisted; a row-virtualized AppKit view in EditorKit with the system find bar | Accepted (pending Supervisor review) | 2026-11-07 |
| [0040](0040-popup-appkit-fields-and-non-affine-card-scale.md) | Find in Files popup: AppKit fields with an explicit height, and a non-affine card scale | Accepted (pending Supervisor review) | 2026-11-07 |
