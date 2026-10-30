# 0023 — One window per project (multi-window, like Xcode)
- **Status:** Accepted
- **Date:** 2026-10-30

## Context
- Until step 8 Kite had one `Window` scene whose content switched between the Welcome screen and one workspace;
  opening another project replaced the workspace and ended its terminals (spec FR-PRJ-08 before this change,
  `docs/spec/01-product.md` glossary "Workspace").
- User decision 2026-10-30: each project opens in its own independent window, like Xcode (brief
  `docs/slp/briefs/09-multi-window.md`). This supersedes the replace-workspace rule.
- Constraints: one composition root, no singletons (CLAUDE.md §3); the login-shell environment is resolved once per
  app run (CLAUDE.md §4, ADR 0007/0020); macOS 14 deployment target.

## Decision
- **Scenes (`App/KiteApp.swift`):** a `Window` scene `AppEnvironment.welcomeWindowID` (first, so it opens at launch)
  and `WindowGroup(id: AppEnvironment.projectWindowID, for: URL.self)` whose value is the project's canonical URL.
  Commands are added once, for the app, and act on the key window.
- **`WorkspaceRegistry`** (`App/ViewModels/WorkspaceRegistry.swift`), owned by `AppEnvironment`, keeps one
  `WorkspaceViewModel` per canonical URL, built by a factory closure from the composition root. Each workspace gets
  its own `WorkspaceLayoutViewModel`, tree, git panel, terminal tabs and error reporter; services, settings and the
  shell environment loader are shared.
- **Open-or-focus:** ⌘O, Open Recent and the Welcome screen validate the folder, record it in recents
  (`ProjectPickerViewModel.open(_:reportingTo:)`), then `openWindow(id:value:)` through `ProjectWindowPresenter`
  (the one view-layer type that opens/dismisses windows). SwiftUI brings an existing window with the same value to
  the front; the registry also returns the existing workspace for an already-open URL.
- **Teardown on the real window close:** `ProjectWindowObserverView` observes the hosting `NSWindow`'s
  `willCloseNotification` (not `onDisappear`) and the window closes its workspace through the registry; when no
  project remains, Welcome opens.
- **Restore through our own list:** `AppSettings.openProjects` (`projects.open`, canonical URLs in open order) is
  written by the registry on every open and close; app quit (`prepareForTermination()`) closes every workspace but
  keeps the list. On launch the Welcome window's task asks `projectsToRestore()` (stored list read at launch,
  validated, missing ones dropped; legacy `projects.lastOpened` migrated once and cleared) and opens those windows.
- **Window tabbing disallowed** on project windows, so ⌘T stays New Terminal Tab (ADR 0018 amended).
- **Pane sizes** stay app-wide settings, but each window has its own `WorkspaceLayoutViewModel` read at creation.
- **Folder gone** (e.g. a window restored by the system): the window reports `ProjectOpenError` in the Welcome
  banner (`ProjectPickerViewModel.project(forWindow:)`), opens Welcome and dismisses itself.

## Alternatives considered
- **Keep the replace-workspace rule** — rejected by the user decision 2026-10-30.
- **Rely only on SwiftUI scene restoration** — rejected: the macOS default "Close windows when quitting an
  application" disables system restoration, which would regress "reopen the last project" (brief 09, design choice).
- **Tear down on `onDisappear`** — rejected: SwiftUI may call it without a close; a close must reliably end
  terminals (brief 09, design choice).
- **One shared `WorkspaceLayoutViewModel`** — rejected: windows side by side would move each other's dividers.

## Consequences
### Positive
- Several projects side by side; each window's shells and watcher live exactly as long as the window.
- No second workspace for the same folder, even if two windows ever presented the same URL.
### Negative
- With projects to restore, the Welcome window appears briefly at launch before it is dismissed.
- Two different window values that canonicalize to the same folder (e.g. a symlink restored by the system) would
  share one workspace; closing either closes it.
- The registry's list and the picker's restore rewrite are two writers of `projects.open`; the registry's next
  write wins (documented in `ProjectPickerViewModel.projectsToRestore()`).
### Follow-ups
- Window tabs, per-project settings, a confirmation before closing a window with running shells, macOS 15
  `restorationBehavior` (out of scope of brief 09).

## Evidence
- Report `docs/slp/reports/09-multi-window.md`: clean gate, test counts, `make perf-launch`, live check with two
  project windows (open, re-open focuses, close ends only that window's shell, quit and relaunch restores, deleted
  folder skipped).

## References
- Brief [`09-multi-window.md`](../slp/briefs/09-multi-window.md), report
  [`09-multi-window.md`](../slp/reports/09-multi-window.md)
- Amends [0018](0018-terminal-session-lifecycle.md); related [0017](0017-typed-settings.md),
  [0014](0014-hosted-app-test-isolation.md)
