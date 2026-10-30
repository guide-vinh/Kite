# 0026 — Editor tabs: one `EditorViewModel` per tab, VS Code preview model, per-project restore in Settings
- **Status:** Accepted (pending Supervisor review of step 18)
- **Date:** 2026-10-30

## Context
- The user added editor tabs to the scope (`../DECISIONS.md`, 2026-10-30 "Scope added by the user: editor tabs").
- Before step 18 a workspace had ONE `EditorViewModel` and an `EditorSelectionFlow` that asked Save / Don't Save /
  Cancel before another selection replaced a dirty document.
- `EditorViewModel` already owned everything per document: buffer and undo, notices, save, the changed-on-disk
  banner, the deleted / read-only state and its own load generation.
- Step 17 (merged into step 18 in round C) added F1 (save refuses a newer disk copy), F2 (rename / trash of the open
  dirty file must not strand edits) and F3 (a silent reload keeps text typed during the load) on the single editor.
- CLAUDE.md §3 (view models `@MainActor @Observable final class`, DI, ≤ 300 lines per file) and §7 (launch < 1 s).

## Decision
- **One `EditorViewModel` per tab.** `EditorTab` (`@MainActor @Observable final class`) = `id`, `url`, `isPreview`,
  `editor`. `EditorTabsViewModel` (one per workspace window, split into `+Closing`, `+Restore`, `+FileEvents`,
  `+Navigation`) owns the ordered tabs and `activeTabID`; `EditorSelectionFlow` is deleted. Closing a tab drops its
  `EditorViewModel` and so its buffer. The step-17 fixes stay inside `EditorViewModel` and therefore hold per tab.
- **Preview model (VS Code).** A single click opens the preview tab (italic, at most one, replaced in place while
  clean); it is pinned by its first edit, a double click (tab, tree row, Changes row) or Keep Open. Opening an open
  file only activates its tab. A folder shows Get Info with no active tab. Selecting another file never asks.
- **Per-tab view state in EditorKit.** `EditorViewState` (selected ranges + scroll origin) is stored in the
  `EditorBuffer` when the controller leaves it and restored, clamped, when it returns; the SwiftUI editor is keyed
  by `.id(tab.id)`.
- **Restore storage.** The typed setting `AppSettings.editorOpenTabs: [EditorTabsRecord]` (a list keyed by the
  standardized project URL: tab URLs, preview flags, active index), written on every change, capped at
  `Limits.maxRememberedEditorTabProjects` projects (oldest dropped). At start, files are checked off the main actor
  (`fingerprint(of:)`), missing ones dropped with a path-free `.debug` log, at most `Limits.maxRestoredEditorTabs`
  (20) restored, and only the active tab is loaded.
- **Renames and trashes (round C, merging step-17 F2).** One mechanism: `MovedURL.rebased` (pure, tested) through
  `EditorTab.moved(from:to:)` → `EditorViewModel.documentMoved(from:to:)`; every tab at or under a renamed item
  follows. Before a Move to Trash the dirty tabs at or under the item are asked about once (Save / Don't Save /
  Cancel; Cancel or a failed save stops the trash); afterwards each such tab keeps its text and shows "deleted on
  disk" instead of closing.
- **⌘W routing.** `CloseCommandRouter` routes to the terminal tab (terminal focused), the active editor tab (editor
  focused, via first-responder reports from EditorKit) or the window.

## Alternatives considered
- **One `EditorViewModel` for all tabs, swapping documents** — rejected: the banner, notices, save state and load
  generation would have to be keyed by tab everywhere; per-tab view models already isolate them.
- **No preview tab (every click opens a permanent tab)** — rejected at first: clicking through the tree would pile up
  tabs; the user asked for VS Code behaviour. **Now the default** (amendment below).
- **Restore through SwiftUI scene storage / window restoration** — rejected: windows are not restorable
  (`isRestorable = false`, step 16) and the typed Settings store is the project rule (§4) and testable with fakes.
- **Close the trashed file's tab (step-17 single-editor behaviour)** — rejected for tabs: the tab can keep the text,
  so nothing is lost even after Don't Save; the question stays so that Save can put the edits into the trashed copy.

## Amendment 2026-10-30 — preview tab opt-in, default off
- **Decision (user):** DECISIONS "2026-10-30 — User decision: no preview tab by default". A single click (tree,
  Changes list, search result) opens a permanent tab, as in Xcode and JetBrains; the preview model above is kept
  unchanged behind Settings › General › "Use preview tab" (`AppSettings.editorUsesPreviewTab`, default `false`).
  The alternative "No preview tab" rejected above is now the default behaviour.
- **Mechanism:** every single-click open goes through `EditorTabsViewModel.openFromSelection(_:)`, which reads the
  setting at open time (`singleClickOpenMode`), so a change applies to open windows at their next click. Off:
  `.permanent` (an open file is only activated; a restored preview tab is pinned by its next click). On: `.preview`
  (step-18 behaviour exactly). Double click, Keep Open and restore are unchanged.
- **Reason:** with the preview tab on, the user saw at most two tabs, because each single click replaced the preview.
- **Evidence:** brief / report 21 (`EditorTabsDefaultOpenTests`, the step-18 preview tests run with the setting on).

## Consequences
### Positive
- Each tab's undo, banner and notices are isolated by construction; the step-17 fixes apply to every tab unchanged.
- Launch cost is one load at most (the active tab).
### Negative
- Memory grows with open tabs (no limit by design; closed tabs release their buffers).
- After Don't Save on a trash, the dirty tab keeps edits that can no longer be saved to that path (Save is disabled
  while "deleted on disk"); the user can copy the text out.
### Follow-ups
- Live checks (double click, middle click, ⌘W / ⇧⌘] / ⌃Tab with real focus, hover, tooltips, VoiceOver, relaunch).
- ⌘1…⌘9, drag reordering and split editors are out of scope.

## Evidence
- Report [`18-editor-tabs.md`](../slp/reports/18-editor-tabs.md), rounds A–C: clean gate exit 0; launch medians
  under 1 s; renders `et-*`.

## References
- Brief [`18-editor-tabs.md`](../slp/briefs/18-editor-tabs.md); amendment: brief
  [`21-compact-editor-header.md`](../slp/briefs/21-compact-editor-header.md)
- `../DECISIONS.md` 2026-10-30 "Scope added by the user: editor tabs"
- Related: [0025](0025-text-file-service.md), [0017](0017-typed-settings.md), [0023](0023-multi-window-per-project.md)
