# 02 — Functional requirements

Spec version 1.0 (Phase 1), 2026-10-29. Index: [README.md](README.md). Terms: [01-product.md](01-product.md#glossary).

**Conventions**
- Every requirement has: Statement, Rationale, Acceptance, Source and a Verification hint. The status is set only in
  [06-traceability.md](06-traceability.md).
- Verification hints name tests as `File.swift::function`. Test file names are unique in the repository. App tests
  live in `AppTests/`; kit tests live in `Packages/<Kit>/Tests/<Kit>Tests/`. Every name was found with grep. "manual"
  means a check in the running app; no test covers it.
- `PROMPT` means `PROMPT-phase1.md`. `DECISIONS` means the decision records in `docs/decisions/` (the dated ones until 2026-11-26 were the
  `docs/DECISIONS.md` log; `make decisions` lists them).

| Area | Code | Count |
|---|---|---|
| Project | `PRJ` | 11 |
| Layout | `LAY` | 9 |
| File tree | `TREE` | 23 |
| Editor | `EDIT` | 42 |
| Git panel | `GIT` | 15 |
| Terminal | `TERM` | 66 |
| Shell environment | `ENV` | 6 |
| Settings | `SET` | 35 |
| Text size | `VIEW` | 3 |
| Themes and appearance | `THEME` | 5 |
| Search | `SEARCH` | 14 |
| Run and problems | `RUN` | 10 |
| Keyboard shortcuts | `KEY` | 14 |
| Localization | `L10N` | 4 |
| Errors | `ERR` | 11 |
| **Total** | | **268** |

---

## PRJ — Project

### FR-PRJ-01 · Open Folder… (⌘O)
- **Statement:** Kite shall offer File > Open Folder… (⌘O). It shows a folder-only, single-selection open panel and
  opens the chosen folder as the project. (A single file opens with File > Open File…, FR-PRJ-11.)
- **Rationale:** This is the main way to start working on a project.
- **Acceptance:** (1) The menu item exists, with the shortcut from `ShortcutRegistry` (⌘O). (2) The panel lets the
  user choose directories only, one at a time. (3) It is shown non-modally (`NSOpenPanel.begin`), so the main thread
  is not blocked. (4) Choosing a folder opens it and adds it to the recents. (5) Cancel changes nothing.
- **Source:** PROMPT "Scope — IN" 2; `App/Commands/ProjectCommands.swift`, `App/Services/Projects/OpenPanelFolderPicker.swift`.
- **Verification hint:** `ProjectPickerViewModelTests.swift::openViaPickerReturnsTheProjectAndPersistsRecents`,
  `::pickerCancelChangesNothing`, `ShortcutRegistryTests.swift::commandOOpensFolder`. Real `NSOpenPanel` flow:
  manual (pending, `docs/slp/reviews/07a-app-shell.md`).

### FR-PRJ-02 · Folder validation
- **Statement:** Kite shall validate a folder before opening it. It stores the folder as a canonical URL
  (standardized, symlinks resolved). A missing path or a path that is not a directory is rejected with a readable
  error, and the current state is left unchanged.
- **Rationale:** A missing or wrong project path must not leave a half-open workspace.
- **Acceptance:** (1) An existing directory is accepted; a symlink to a directory resolves to its target. (2) A
  missing path gives `ProjectOpenError.notFound`. (3) A regular file gives `.notADirectory`. (4) Both errors are shown
  in the banner. The open workspace and the recents do not change.
- **Source:** `CLAUDE.md §6` (errors visible); as built (`App/Services/Projects/FileManagerFolderValidator.swift`).
- **Verification hint:** `FileManagerFolderValidatorTests.swift::existingDirectoryIsAccepted`, `::missingPathIsNotFound`,
  `::regularFileIsNotADirectory`, `::symlinkToDirectoryResolvesToCanonicalURL`;
  `ProjectPickerViewModelTests.swift::openingMissingPathShowsNotFoundAndKeepsRecents`, `::openingRegularFileShowsNotADirectory`.

### FR-PRJ-03 · Recent projects list
- **Statement:** Kite shall keep a recent projects list: most recent first, no duplicates, at most
  `Limits.maxRecentProjects` (10) entries, persisted under the setting `projects.recent`.
- **Rationale:** Reopening a project should take one click.
- **Acceptance:** (1) Opening a project puts it first. (2) Reopening an entry moves it to the front without a
  duplicate. (3) A path with and without a trailing slash counts as one entry. (4) Beyond 10 entries the oldest is
  dropped. (5) The list is written to Settings on every change.
- **Source:** PROMPT "Scope — IN" 2; `App/Models/Window/RecentProjectsList.swift`, `App/Constants/Limits.swift`.
- **Verification hint:** `RecentProjectsListTests.swift::insertPutsNewestFirst`, `::reinsertingMovesToFrontWithoutDuplicates`,
  `::trailingSlashVariantCountsAsDuplicate`, `::capDropsOldest`, `::initDeduplicatesAndCaps`;
  `ProjectPickerViewModelTests.swift::openViaPickerReturnsTheProjectAndPersistsRecents`.

### FR-PRJ-04 · Recents on the welcome screen and in the menu
- **Statement:** Kite shall show the recent projects on the welcome screen (name, path with `~`) and in
  File > Open Recent. Each entry opens its project. A single entry can be removed (context menu "Remove"), and the
  whole list can be cleared (Clear Recents; disabled when the list is empty).
- **Rationale:** The list must be easy to reach and to keep tidy.
- **Acceptance:** (1) The welcome screen lists every recent, or shows "No recent projects". (2) The Open Recent menu
  lists every recent by folder name. (3) Remove and Clear update the list and persist it.
- **Source:** PROMPT "Scope — IN" 2; `App/Views/Window/Launch/RecentProjectsListView.swift`, `App/Commands/ProjectCommands.swift`.
- **Verification hint:** `ProjectPickerViewModelTests.swift::removeRecentPersists`, `::clearRecentsPersists`; menu and
  list appearance: manual. Known limitation: two recents with the same folder name look the same in the menu
  (`docs/slp/reports/07a-app-shell.md`).

### FR-PRJ-05 · Missing recent folders
- **Statement:** Kite shall mark a recent project whose folder no longer exists as missing, without removing it. The
  entry is dimmed and disabled, with the label "Folder not found". Opening it shows the not-found error and keeps
  the entry.
- **Rationale:** A folder on an unmounted drive may come back, so it should not be deleted from the list.
- **Acceptance:** (1) Availability is re-checked on launch and whenever the list changes. (2) A missing folder is
  shown as unavailable, with the missing-folder icon, and its menu item is disabled. (3) Opening it gives
  `ProjectOpenError.notFound`, and the list is unchanged.
- **Source:** brief `docs/slp/briefs/docs-spec.md` ("recents incl. missing folders"); as built
  (`App/ViewModels/Projects/ProjectPickerViewModel.swift`, `App/Models/Window/RecentProjectItem.swift`).
- **Verification hint:** `ProjectPickerViewModelTests.swift::missingRecentIsMarkedUnavailable`,
  `::openingMissingRecentShowsNotFoundAndKeepsEntry`.

### FR-PRJ-06 · Restore the open project windows on launch
- **Statement:** Kite shall persist its project windows (setting `projects.windows`): one record per window with its
  id, its projects (canonical URLs in rail order) and its active project, written on every open, switch, reorder and
  close, but not by the closes of an app quit. `projects.open` (all projects in rail order) is still written. On
  launch (`ProjectPickerViewModel.windowsToRestore()`, once per app run, from the values stored at launch) it reopens
  one window per stored record that still has a folder, with its projects in stored order and its active project
  (mapped to its canonical URL); when the active folder is gone the window shows its first remaining project. Missing
  folders are skipped without an error; a folder stored in two records (also in two spellings, e.g. through a
  symlink) is kept only in the first; a window left without folders is dropped; when anything was dropped,
  `projects.windows` and `projects.open` are rewritten without it. Migration: when `projects.windows` was never
  written, the stored `projects.open` becomes one window (active: the legacy `projects.lastOpened` when listed, else
  the first); when `projects.open` is empty too and `projects.lastOpened` is set, that one folder is restored once and
  the legacy value is cleared. The Welcome window is dismissed if at least one window opened. Under tests
  (`KITE_UNDER_TEST=1`) it never restores.
- **Rationale:** Users usually continue where they stopped. A missing folder is not the user's mistake, so no
  error is shown. Kite keeps its own records because the system's window restoration is off when "Close windows when
  quitting an application" is on (the macOS default). Brief 42c made the window the restore unit (FR-PRJ-10).
- **Acceptance:** (1) Each stored window is reopened with its projects in order and its active project. (2) Missing
  folders are skipped silently and removed from the records; a missing active project falls back to the window's
  first project; a window without folders is dropped; a folder in two windows stays in the first only. (3) Migration
  from `projects.open` (one window) and from the legacy last project (once). (4) Restoring runs at most once per app
  run; it reads the values stored at launch. (5) Quitting keeps the records. (6) A project window whose folder is
  gone (e.g. restored by the system) shows the error in the Welcome window's banner, opens Welcome and closes itself.
- **Source:** user decision 2026-10-30 (multi-window), ADR 0023, brief 42c; `App/ViewModels/Projects/ProjectPickerViewModel.swift`
  `windowsToRestore()`, `project(forWindow:)`; `App/Models/Window/ProjectWindowRecord.swift`;
  `App/ViewModels/Window/ProjectWindowsModel+Restore.swift`; `App/Views/Window/Launch/RootView.swift`.
- **Verification hint:** `ProjectWindowRecordsRestoreTests.swift` (all: stored records, real temporary folders);
  `ProjectRestoreTests.swift` (all: migration from `projects.open` and the legacy value);
  `ProjectWindowsModelTests.swift::restoreRunsOnceAndSkipsKnownWindowsAndProjects`,
  `::quittingKeepsTheRecordsForTheNextLaunch`;
  `ProjectPickerViewModelTests.swift::projectWindowWithAMissingFolderReportsToTheWelcomeBanner`;
  `AppEnvironmentIsolationTests.swift::underTestRestoresNothing`. Live relaunch: report 09 (one window per project,
  before 42c).

### FR-PRJ-07 · Window title
- **Statement:** Kite shall title each project window with its project's folder name, or "<file> — <project>" while
  a file is open in the editor, and the Welcome window with the app name (from the bundle). The welcome headline
  contains the app name. The title is set for the Window menu, Mission Control and VoiceOver; the title bar itself
  does not draw it (`windowToolbarStyle(.unifiedCompact(showsTitle: false))`).
- **Rationale:** The user can tell which project (and file) a window shows. `CLAUDE.md §4` says the app name comes
  from the bundle.
- **Acceptance:** (1) A project window's title is the project name, or "<file> — <project>" (table `Editor`,
  `editor.window.title`) while a file is open; the Welcome window's is the app name. (2) The app name is read from
  `CFBundleDisplayName`, then `CFBundleName`, then the process name.
- **Source:** `CLAUDE.md §4` (identifiers); `App/Composition/AppEnvironment.swift` `appName(from:)`;
  `App/Views/Window/ProjectWindowContent.swift`; `WorkspaceViewModel.windowTitle`.
- **Verification hint:** `ProjectPickerViewModelTests.swift::welcomeTitleContainsAppName`,
  `::openViaPickerReturnsTheProjectAndPersistsRecents` (`windowTitle` is the app name);
  `EditorTabsWorkspaceTests.swift::windowTitleNamesTheActiveTab`; live window names (reports 09 and 15 round D:
  "Main.swift — EdProj"). The bundle lookup order of `appName(from:)` (acceptance 2) is untested.

### FR-PRJ-08 · One workspace per project, several projects per window
- **Statement:** Kite shall give each open project its own workspace (file tree, watcher, Quick Open index, git
  panel, terminal tabs, editor tabs, error banner), one per canonical folder URL. A project window holds one or more
  projects (its rail tiles) and shows its active one; a project is never in two windows. Where an opened project goes
  (the current window by default, or a new window) follows FR-PRJ-10 ("Open projects in"); opening a project that is
  already open makes it the active project of its window and brings that window to the front. A workspace's
  background work (file watching, the first tree listing and index build, git connection) runs once, from the moment
  its window claims it until it closes, also while another project of the window is shown. Closing a project window
  saves pane sizes and ends the terminal sessions and file watching of all its projects only; Close Project ends that
  one project's. When the last project window closes, the Welcome window opens. Menu commands act on the key
  window's active project.
- **Rationale:** Work on several projects side by side (user decision 2026-10-30, ADR 0023, which until step 42c gave
  each project its own window; since 2026-11-11, brief 42c, a window holds several projects and the rail is
  app-wide). Shells must not keep running for a project that was closed; a project not shown must stay current.
- **Acceptance:** (1) The same canonical URL twice gives the same workspace and one entry. (2) Two projects get
  independent workspaces. (3) Closing A terminates A's sessions only; B's keep running. (4) With no project window
  left, Welcome is shown (not while the app quits). (5) Switching projects in a window restarts no background work
  (no re-listing, no index rebuild, one watcher stream) and a project not shown still receives its file events;
  closing it ends its watcher stream.
- **Source:** user decision 2026-10-30; ADR 0023; brief 42c and its fix round (brief 42 Peer 4);
  `App/ViewModels/Window/Workspace/WorkspaceRegistry.swift`, `App/ViewModels/Window/Workspace/WorkspaceViewModel+Start.swift`,
  `App/Views/Window/ProjectWindowView.swift`, `App/Views/Window/ProjectWindowPresenter.swift`.
- **Verification hint:** `WorkspaceRegistryTests.swift::sameURLTwiceReturnsTheSameWorkspaceWithOneEntry`,
  `::twoURLsGetIndependentWorkspaces`, `::closingAEndsOnlyItsTerminalsAndDropsItFromTheList`;
  `TerminalTabsLifecycleTests.swift::closingOneProjectWindowEndsOnlyItsTerminals`;
  `WorkspaceLifetimeTests.swift` (all, criterion 5);
  `ProjectWindowSwitchHostedTests.swift::switchingRestartsNoBackgroundWorkAndAHiddenProjectStillWatches` (5),
  `::aRunningTerminalAndEditorTabsSurviveSwitchingAwayAndBack`; FR-PRJ-10's tests for placement. Live: report 09
  (from before 42c: two windows, re-open focuses, close ends only that window's shell).

### FR-PRJ-09 · Open errors in the banner
- **Statement:** Kite shall show a project-open error in an error banner until the user dismisses it or a later
  open succeeds: in the key project window's banner when the command came from a project window, otherwise in the
  Welcome window's banner.
- **Rationale:** `CLAUDE.md §6`: errors are visible to the user and never silently swallowed.
- **Acceptance:** (1) A failed open from a user action sets the banner message of the window it came from. (2)
  Dismiss clears it. (3) A successful open clears the Welcome banner.
- **Source:** `CLAUDE.md §6`; `App/Commands/ProjectCommands.swift`, `App/Views/Window/Launch/RootView.swift`,
  `App/Views/Window/ProjectWindowContent.swift`.
- **Verification hint:** `ProjectPickerViewModelTests.swift::dismissErrorClearsIt`, `::successfulOpenClearsPreviousError`,
  `::openFailureWithAReporterGoesToThatReporterOnly`, `::openFailureWithoutAReporterGoesToTheWelcomeBanner`;
  `LocalizationTests.swift::projectOpenErrorDescriptionIsLocalized`.

### FR-PRJ-10 · Open projects in the current window
- **Statement:** A project window shall hold an ordered list of projects (its rail tiles in rail order) and show one
  active project; a project is in at most one window. Every open (File → Open Folder… and Open Recent, the rail's
  "+" and recents, the Welcome window, the project switcher's recents, a folder dropped on the Dock icon or passed to
  `open -a Kite <folder>`; a file from those goes to FR-PRJ-11) goes through one choke point (`ProjectWindowRouter.place`): a project already in a window
  becomes that window's active project and the window comes forward; otherwise, with Settings → General → "Open
  projects in" = Current window (default, setting `projects.openTarget`), it joins the current window (the project
  window that was key last) and becomes active; with New window, or when no project window exists, it gets a window
  of its own. Switching projects keeps each project's workspace (running shells, terminal and editor tabs, tree,
  Changes, tool windows) and its views: a project's views are built the first time it is shown and then kept,
  invisible, not hit-testable and publishing nothing to the menus while another project is shown, so a switch rebuilds
  nothing and the tree and Changes keep their scroll positions and selection (UX1-01). The keyboard goes back to the
  part of the shown project that had it (the editor, Files, Changes, the commit field or the terminal), or to the
  focus fallback (FR-KEY-13) when that part is gone or nothing had it; a hidden project's terminal never takes the
  keyboard (UX1-02). A card still open in the project (⌥⌘N leaves it open) gets the keyboard back for its field; no
  view of a hidden project (its terminal, a card's field, a list) takes the keyboard, also when a key that waited for
  git (FR-KEY-13) ends while another project is shown: that key is dropped (review A M1, M2). The editor's Get Info
  card and a rail tile's hover hint close when their project is hidden (review A M3, m1). A switch to a project of another window moves that window onto the source window's frame only
  when the frames differ, without a synchronous draw (UX1-04). The rail stays app-wide: a tile of this window switches here,
  a tile of another window activates it there and brings that window forward (also ⌃⌘P and Go to Project 1–9).
  Closing the window closes all its projects (one Terminate / Cancel question over every project's busy tabs, then
  Save / Don't Save per project, each shown in its project); Close Project on one of several closes only it (its own
  questions, the Terminate / Cancel one worded for the project: "Do you want to terminate running processes in this
  project?") and the window shows the next. Each window's projects and active one persist (`projects.windows`) and
  are restored at launch (FR-PRJ-06), the window that was key at quit in front again (BASICS3 W23); when that was never written, `projects.open` becomes one window (active
  `projects.lastOpened` if listed, else the first). `projects.open` is still written (rail order). A folder from the
  Dock or `open -a` waits for the launch restore (`SystemFolderOpener`), so at a cold launch it joins the restored
  window (the first restored window while none has a view yet) instead of getting its own. A bell in a
  project that is not the active project of an on-screen window marks its tab, its rail tile (top-left dot), its
  expanded rail row and its project switcher row (`bell.fill` glyph); showing that project clears them all. The status
  glyphs have tooltips (brief 43 B3): each glyph of an expanded row and a switcher row says what it means ("12
  uncommitted changes", "Terminal running", "Claude running", "Terminal bell rang"; VI "12 thay đổi chưa commit",
  "Terminal đang chạy", "Claude đang chạy", "Chuông terminal đã reo"). A collapsed tile has no tooltip (report R1,
  2026-11-15): its hover hint (after 0.5 s of rest) names every state, the bell included, in a card beside the tile
  that never takes the pointer or the keyboard and goes at once on mouse-down or exit, so one click on a tile always
  switches, also the click that brings the window back from another app (UX1-12). Amends FR-PRJ-06 (restore unit is the window) and FR-PRJ-08 (a window may hold
  several projects).
- **Rationale:** User, 2026-11-11 (brief 42c): opening a project should load into the current window as the active
  project, not open a second window, unless changed in Settings.
- **Acceptance:** (1) Each setting places opens as above; the default is Current window. (2) No duplicate project in
  any window. (3) A running terminal and editor tabs survive switching away and back (no new session, no reload).
  (4) Records are written on open, switch, close; restore makes one window per record with its active project;
  migration from `projects.open`; a second view for the same window id, or one without a record, closes itself
  (no duplicate window from system restoration). (5) Close window / Close Project behave as above. (6) The row reads
  "Open projects in: Current window / New window" (VI "Mở dự án trong: Cửa sổ hiện tại / Cửa sổ mới"). (7) A
  background bell shows in the project's row glyphs and switcher row and clears when the project is shown. (8) The
  glyph tooltips and the hint's lines read as above in EN and VI. (9) One click on a tile switches while its hint
  shows; the hint covers no tile. (10) A switch rebuilds no view of either project: the tree keeps its scroll
  position and selection, and a hidden, idle project is not re-rendered by the other projects' switches. (11) Focus
  the editor, Files or the terminal, switch away and back: the same part has the keyboard, and the terminal never took
  it on the way; with that part hidden meanwhile, the fallback has it. (12) A cross-window switch between equal frames
  sets no frame; between different frames it sets the source's frame with `display: false`. (13) A card open when
  its project hid (Quick Open, Search Everywhere, Go to Line, Find in Files, Command History, the branch popup, the
  discard and amend cards, the project switcher) has the keyboard in its field when the project is shown again; the
  hidden card's field never took it from the shown project. (14) A tool-window key that waited for git, whose git
  ends while another project is shown, focuses nothing of the hidden project.
- **Source:** brief 42c, brief 43 B1/B3 (`App/Models/Projects/Rail/ProjectRailGlyph.swift`,
  `App/Views/Projects/Rail/ProjectRailRowGlyphs.swift`, `App/Views/Projects/Rail/ProjectRailTileView.swift`); `App/Services/Window/ProjectWindowRouter.swift`, `App/ViewModels/Window/ProjectWindowsModel*.swift`,
  `App/Services/Window/ProjectWindowCoordinator.swift`, `App/Views/Window/ProjectWindowView.swift`,
  `App/Views/Window/ProjectWindowHooks.swift`, `App/KiteAppDelegate.swift` (`application(_:open:)`).
- **Verification hint:** `ProjectWindowRouterTests.swift` (all), `ProjectWindowsModelTests.swift` (all),
  `ProjectWindowCoordinatorTests.swift` (all), `ProjectWindowHooksTests.swift` (all),
  `ProjectWindowSwitchHostedTests.swift::aRunningTerminalAndEditorTabsSurviveSwitchingAwayAndBack`,
  `OpenProjectsInSettingsTests.swift` (all), `ProjectRestoreTests.swift` (all),
  `ProjectWindowRecordsRestoreTests.swift` (all), `SystemFolderOpenerTests.swift` (all),
  `ProjectWindowSwitchMaximizeHostedTests.swift` (all), `ProjectBellGlyphTests.swift` (all),
  `ProjectRailGlyphHelpTests.swift` (all), `ProjectRailAccessibilityTests.swift::popoverLines`,
  `ProjectRailHintStateTests.swift` (all), `ProjectRailHoverClickTests.swift` (all; live: report R1);
  `ProjectWindowKeptAliveHostedTests.swift` (all, 10), `ProjectSwitchFocusHostedTests.swift` (all) and
  `WorkspaceFocusOwnerTests.swift` (all) (11), `ProjectWindowFrameMatchTests.swift` (all, 12); switch cost:
  `ProjectSwitchCostTests.swift` (opt-in, `KITE_PERF_TESTS=1`; report UX1-peer-1); renders
  `OpenInWindowSnapshotTests` (`general-open-in-*`, `open-in-window-three-projects-*`). The Dock drop and the
  menu/button wiring of each entry point are verified by code review and live check only.

### FR-PRJ-11 · Open File… (⌥⌘O), files from the Dock and `open -a`
- **Statement:** Kite shall open a single file from File > Open File… (⌥⌘O in both keymap presets, right after Open
  Folder…; a files-only, multiple-selection panel shown non-modally), from a file dropped on the Dock icon, and from
  `open -a Kite <file>` (a second `CFBundleDocumentTypes` entry: `public.data`, role Editor, `LSHandlerRank` None, so
  Kite never becomes the default app). All three go through one router (`FileOpenRouter`), which first waits for the
  launch restore, then opens each file in turn (the last one ends active), in a permanent tab: (1) a file inside an
  open project of any window (canonical paths, symbolic links resolved; nested roots: the deepest wins) opens in that
  project, which becomes the active project of its window; the window comes forward and the tree / Changes selection
  moves to the file as a tree click would; (2) otherwise, with a project window on screen, it opens in the current
  window's active project (at a cold launch the restored window awaiting its view) and the selection moves to the
  file as an activated tab's does, so no row of the tree stays selected and a click on the row selected before opens
  its file again (ADR 2026-12-14 an-outside-file-takes-the-selection) — a normal tab of that project (restored with it, its breadcrumb shows the whole path, Reveal in File Tree and Copy
  Relative Path are disabled); (3) otherwise its folder opens as a project the normal way (validation, recents,
  "Open projects in"), its remembered tabs are restored, and the file opens after them — except when that folder is
  the home folder, a volume root or `/`: then nothing opens and the Welcome banner says "Kite opens a file in a
  project window. Open a project first, or move “…” into a folder." A maximized terminal is restored first. The
  editor's read-only, too-large and binary notices apply unchanged. Folders (also packages) handed over by the system
  keep opening as projects (FR-PRJ-10).
- **Rationale:** Roadmap "First step after V1" (`docs/slp/ROADMAP-ide.md`); Supervisor decisions 2026-11-20
  (`docs/DECISIONS.md`, SFO).
- **Acceptance:** (1) The menu item and ⌥⌘O exist in both presets without conflict; the key reaches the menu also
  with a terminal focused. (2) Cases 1–3 place the file as above. (3) Several files open in turn, the last active.
  (4) The remembered tabs of a project opened for the file are kept. (5) The home folder, a volume root and `/` are
  refused with the Welcome banner message. (6) A missing, unreadable or non-file item gives a localized error
  (`FileOpenError`, EN + VI) in the current project window's banner, else the Welcome banner; never swallowed.
  (7) The system's folders and files are split (`KiteAppDelegate`); items that arrive before the first window wait.
  (8) The built app's `Info.plist` lists both document types. Known limitation: a file outside every project gets no
  live file-system watching; it is checked against the disk on tab and app activation.
- **Source:** brief SFO-peer-1; `App/Services/Files/FileOpenRouter.swift`, `App/Services/Files/OpenPanelFilePicker.swift`,
  `App/Services/Files/FileManagerOpenedFileInspector.swift`, `App/Services/Files/FileManagerOpenedItemClassifier.swift`,
  `App/KiteAppDelegate.swift`, `App/Commands/ProjectCommands.swift`, `App/Models/Files/Opening/FileOpenError.swift`,
  `App/Models/Projects/ProjectFolderBreadth.swift`, `App/Models/Projects/ProjectRootMatch.swift`, `project.yml`.
- **Verification hint:** `FileOpenRouterTests.swift` (all), `FileOpenRouterNoWindowTests.swift` (all),
  `FileManagerOpenedFileInspectorTests.swift` (all), `ProjectFolderBreadthTests.swift` (all),
  `KiteAppDelegateOpenTests.swift` (all), `OpenFileShortcutTests.swift` (all),
  `KeymapKeyDispatchTests.swift::menuKeysWithTerminalFocusRunTheMenuAndSendNoBytes`,
  `LocalizationTests.swift::projectOpenErrorDescriptionIsLocalized`; `plutil -p` on the built app's `Info.plist`.
  The real panel, the Dock drop and `open -a` are verified by live check only.

### FR-PRJ-12 · Linked worktrees grouped under their main repository on the rail
- **Statement:** A project that is a linked worktree of an open project shall sit on the rail directly under that
  main repository's tile, as its child: expanded, an indented row with its branch name in full and the same status
  marks; collapsed, a smaller tile joined to the parent tile in the parent's avatar colour, with at most two marks
  (agent state first). A linked worktree whose main repository is not open is its own tile, marked as a worktree
  (glyph with an accessibility label, the text says it). The group moves as one (drag, Move Up/Down, VoiceOver
  actions); a child cannot leave its group and shows no move items. The active bar, badges, the "+N" overflow (whole
  tiles only) and the context menu (Remove Worktree…, FR-GIT-27) keep working. Each child's accessibility value
  names the worktree and every status.
- **Rationale:** ADE roadmap G5: several agents on one repo stay visibly one repo; ADR 2026-11-25 "G5: linked
  worktrees are grouped under their main repo on the rail".
- **Acceptance:** (1) grouping, order and colour; (2) the orphan worktree tile; (3) group moves and the child's
  missing move items; (4) overflow with children; (5) at most two marks on a child tile; (6) accessibility value;
  (7) one click on a child tile switches within the budget; (8) renders collapsed and expanded, Medium light and
  Extra Large dark.
- **Source:** brief G5; `App/Models/Projects/Rail/ProjectRailEntry.swift`, `ProjectRailArrangement.swift`,
  `App/Views/Projects/Rail/ProjectRailChildRowContent.swift`.
- **Verification hint:** `AppTests/ProjectRailWorktreeTests.swift`, `AppTests/WorktreeLatencyHostedTests.swift`,
  `AppTests/Snapshots/ProjectRailWorktreeSnapshotTests.swift`.
---

### FR-PRJ-13 · A click on the Dock icon brings the project window back
- **Statement:** A click on the Dock icon (and `open -a Kite` without a file) shall bring Kite to the front and: (a) with
  a project window on screen, hidden with the app (⌘H) or on another Space, open and restore nothing; (b) with every
  project window minimised, restore the one used last; (c) with no project window left, bring back the one closed last
  in this run, with its projects, its active project and its frame, and dismiss Welcome; (d) with none closed in this
  run, or the last one left without projects, show Welcome. Settings, the terms window, Welcome and the menu bar panel
  are not project windows. Until the terms are accepted and the launch restore is done, and while Kite quits, Kite
  opens nothing of its own. The menu bar's Open Kite (FR-TERM-85) does the same and also brings a project window that
  is on screen forward.
- **Rationale:** PO report on 0.1.14: the click did not bring the window back. The system's default does nothing while
  any window is on screen, Settings included, and shows Welcome after the project window was closed.
- **Acceptance:** (1) to (4): (a) to (d), also with Settings open. (5) Two clicks in a row open one window. (6) Nothing
  opens before the terms and the restore. (7) The reopened window opens as any project does: no command is typed.
- **Source:** ADR 2026-12-09-dock-click-brings-the-project-window-back; `App/Models/Window/AppReopenAction.swift`,
  `App/Services/Window/ProjectWindowRouter+Reopen.swift`, `App/KiteAppDelegate.swift`.
- **Verification hint:** `AppReopenActionTests.swift`, `ProjectWindowRouterReopenTests.swift` (all); hosted real clicks:
  `scripts/live-check/audit3/steps/dockreopen/hosted.list`.

### FR-PRJ-14 · A double click on the top of a window does what System Settings says
- **Statement:** A plain double click on an empty part of a Kite window's top band (the title bar, the gutter above
  the panels, the empty space of the panels' top row and of the sidebar's top) shall do what System Settings > Desktop
  & Dock > "Double-click a window's title bar to" says: Zoom and Fill zoom (a second double click restores), Minimize
  minimizes, Do Nothing does nothing. Kite reads the value (`AppleActionOnDoubleClick`, then the old
  `AppleMiniaturizeOnDoubleClick`) at each click and never writes it. Tabs, buttons, pills, fields, the traffic lights,
  the editor and the terminal keep their own clicks; a held modifier key, full screen, a window with a sheet, panels and
  fixed-size windows (Zoom) are left alone.
- **Rationale:** PO report: "Double-clicking the top of the window (title bar or toolbar area) does not zoom the
  window." Kite's content runs under a transparent title bar, so AppKit's own title-bar double click never reached the
  band (hosted control, TITLEZOOM).
- **Acceptance:** (1) Zoom at every empty point of the band, in Split and Tabs, with and without an editor tab, in a
  second project window; a second double click restores. (2) A double click on a tab does not zoom. (3) Full screen,
  Settings and Welcome: nothing moves. (4) Minimize, when set, minimizes. (5) The value is read at each click.
- **Source:** ADR 2026-12-09-title-band-double-click-by-hit-test; `App/Views/Window/Chrome/TitlebarDoubleClickMonitor.swift`,
  `TitlebarDoubleClickTarget.swift`, `TitlebarDoubleClickAction.swift`.
- **Verification hint:** `TitlebarDoubleClickTests.swift`, `TitlebarDoubleClickHitTestTests.swift` (all); hosted real
  double clicks: `scripts/live-check/audit3/steps/titlezoom/f01-fix.steps`.

## LAY — Layout

### FR-PRJ-15 · Drop files on a window to open them
- **Statement:** Kite shall open files dragged from another app, or a row dragged from the Files tree, onto an editor
  pane (code, Markdown, image, diff, the empty state) or its tab strip: each in a permanent tab of the project shown
  there, in the pane under the pointer, the last one active, wherever the file lies (also inside another open project). A
  file that already has its tab in the other pane moves to the pane it was dropped on. A folder opens as a project
  (FR-PRJ-10), after the files. Nothing is copied or moved, and the open document's text does not change. While files
  hover, the pane is highlighted (with a terminal tab shown: its strip). A terminal keeps inserting the path
  (FR-TERM-45), the Files tree keeps copying (FR-TREE-24), and text and tab drags work as before. Welcome takes files as
  well as folders: each file opens in the open project that holds it, else in its own project (FR-PRJ-11 case 3). The
  files open when the drag has ended, never during it. The window dropped on becomes the current one; errors show in it.
  A file the tree does not show takes the selection as in FR-PRJ-11 case 2. The highlight lies under the path bar;
  over a terminal tab it covers the strip. While a tab is dragged the panes take no files, so the tab reaches the strips
  and their edges.
- **Rationale:** ADR 2026-12-09 files-dropped-on-the-editor-open; ADR 2026-12-14 no-file-drop-area-during-a-tab-drag;
  ADR 2026-12-14 an-outside-file-takes-the-selection.
- **Acceptance:** As in the statement, in Split and Tabs layouts, split panes, full screen and a second window.
- **Source:** `App/Views/Files/FileOpenDropView.swift`, `App/Views/Editor/Tabs/EditorPaneFileDrop.swift`,
  `App/Views/Editor/Tabs/EditorPanesView.swift`, `App/Services/Files/DroppedItemsOpener.swift`,
  `App/Services/Files/FileOpenRouter.swift`, `App/Views/Files/WorkAfterDrag.swift`.
- **Verification hint:** `AppTests/FileOpenDropViewTests.swift`, `AppTests/DroppedItemsOpenerTests.swift` (all); real
  drags: `scripts/live-check/audit3/steps/dropopen/`, hosted run only.

### FR-LAY-01 · Three areas
- **Statement:** With a project open, Kite shall show three areas: the sidebar on the left, and on the right the
  main area above the bottom (terminal) panel.
- **Rationale:** The Phase 1 layout.
- **Acceptance:** The workspace shows all three areas, split by two draggable dividers.
- **Source:** PROMPT "Scope — IN" 7; `App/Views/Window/Workspace/WorkspaceView.swift`, `App/Views/Window/Workspace/WorkspaceSplitView.swift`.
- **Verification hint:** `WorkspaceSplitCoordinatorTests.swift` (hosted split view); appearance: manual.

### FR-LAY-02 · Resizing with limits
- **Statement:** Kite shall let the user drag the sidebar width and the bottom panel height within limits:
  sidebar 160–480 pt, bottom panel at least 100 pt. The main area keeps at least 300 pt width and
  `Layout.mainAreaMinHeight(at:)` height (Medium 144 pt; it follows the UI text size). Since UX2-01 the sidebar gives
  way first: on a drag and on a window resize it may take only what leaves the main area
  `Layout.mainAreaTerminalWidth` (680 pt: 80 terminal columns at the default 12.5 pt terminal font), never less than
  its own minimum (`SidebarWidthRule`); a width it gives up is not stored and comes back when the window has room. Its
  480 pt maximum is therefore reached from a 1212 pt window (with the collapsed rail). Since step 42 B the bottom
  panel (the terminal) has no fixed maximum (was 600 pt): it can be dragged up until the main area is at its minimum
  height. A stored panel height taller than the current window shows clamped and is not rewritten unless the user
  drags; it shows in full again in a window tall enough. The default height (`Layout.bottomPanelDefaultHeight`) is
  unchanged.
- **Rationale:** The user can resize the panes without making one disappear.
- **Acceptance:** (1) Drag positions are clamped to `Layout.sidebarMinWidth`/`sidebarMaxWidth`,
  `bottomPanelMinHeight`, `mainAreaMinWidth`/`mainAreaMinHeight(at:)`. (2) Out-of-range stored values are clamped on
  load (a non-finite panel height gives the default). (3) In a 1100 pt window the panel passes 600 pt and stops with
  the main area at its minimum, at every UI text size; a stored 900 pt panel in a 720 pt window shows clamped, is not
  written, and shows 900 pt when the window grows.
- **Source:** PROMPT "Scope — IN" 7; `App/Constants/Layout.swift`, `App/ViewModels/Window/Workspace/WorkspaceLayoutViewModel.swift`,
  `App/Views/Window/Workspace/WorkspaceSplitCoordinator.swift`.
- **Verification hint:** `SidebarWidthRuleTests.swift` (all), `TerminalMinimumWindowColumnsTests.swift` (all), `WorkspaceLayoutViewModelTests.swift::updatesAreClampedToLayoutBounds`,
  `::outOfRangeStoredValuesAreClamped`, `::tallAndNonFiniteHeights`;
  `WorkspaceSplitCoordinatorTests.swift::dividerMoveIsReportedAndSaved`;
  `TerminalPanelHeightSplitTests.swift::panelGrowsPastTheOldMaximumUntilTheMainAreaMinimum`,
  `::tallStoredHeightSurvivesAWindowTooShortToShowIt`; renders `TerminalReadingSnapshotTests` (`read-tallest-*`).

### FR-LAY-03 · Persisted pane sizes
- **Statement:** Kite shall persist the sidebar width and the bottom panel height through Settings
  (`layout.sidebarWidth`, `layout.bottomPanelHeight`). It writes them `Timing.layoutSaveDebounce` (500 ms) after the
  last divider move, and at once when the workspace disappears, closes, or the app terminates. It restores them on
  the next launch.
- **Rationale:** PROMPT: "sizes persisted".
- **Acceptance:** (1) Nothing is written before the debounce elapses. (2) It is written after the debounce. (3)
  `saveNow()` writes at once. (4) Stored sizes are applied when the split view attaches to its window, without being
  written back.
- **Source:** PROMPT "Scope — IN" 7; `CLAUDE.md §4` (Settings, named durations).
- **Verification hint:** `WorkspaceLayoutViewModelTests.swift::updateIsNotSavedBeforeDebounceElapses`,
  `::updateThenFlushPersists`, `::saveNowPersistsImmediately`, `::initialSizesReadFromStore`, `::defaultsWhenNothingStored`;
  `WorkspaceSplitCoordinatorTests.swift::storedSizesAreAppliedWhenAttachedToWindowWithoutWritingToStore`. Sizes after
  a real relaunch: manual (pending).

### FR-LAY-04 · Window resize goes to the main area
- **Statement:** When the window is resized, Kite shall keep the sidebar width and the bottom panel height, and let
  the main area absorb the change.
- **Rationale:** Side panes keep the sizes the user chose.
- **Acceptance:** After a window resize, the sidebar and bottom sizes are unchanged (holding priorities
  `Layout.sidePaneHoldingPriority` 260 > `mainPaneHoldingPriority` 250).
- **Source:** as built (`App/Views/Window/Workspace/WorkspaceSplitCoordinator.swift`, `App/Constants/Layout.swift`).
- **Verification hint:** `WorkspaceSplitCoordinatorTests.swift::windowResizeKeepsSidebarAndBottomSizes`.

### FR-LAY-05 · Window size
- **Statement:** Kite shall open the Welcome window and each project window at 1100 × 720 pt by default; no window
  can be made smaller than 720 × 420 pt (640 before UX2-01; scaled with the UI text size, plus the expanded rail).
- **Rationale:** The minimum leaves room for every pane's minimum size and a usable terminal: at the minimum the
  terminal shows 53 columns at Medium (79 with the sidebar hidden; 37 / 68 before), 71 at Extra Large (108; 50 / 94
  before). 720 is half of a 1440 pt display, so side-by-side tiling still fits.
- **Acceptance:** `Layout.windowDefaultWidth`/`Height` = 1100/720 on both scenes; `Layout.windowMinWidth`/`Height`
  = 720/420, applied in `RootView` (Welcome) and `ProjectWindowContent` / `ProjectWindowView` (project windows).
- **Source:** as built (`App/KiteApp.swift`, `App/Views/Window/Launch/RootView.swift`, `App/Views/Window/ProjectWindowContent.swift`,
  `App/Constants/Layout.swift`).
- **Verification hint:** code review of the named files; manual.

### FR-LAY-06 · App-wide pane sizes, per-window dividers
- **Statement:** Kite shall store one set of pane sizes for every project (app-wide, not per project). Each project
  window has its own pane-size state, read from the stored sizes when the window opens, so dragging a divider in one
  window does not move the others; the sizes of the window resized last are saved and used by the next window.
- **Rationale:** There is a single settings key per size; windows side by side must not move each other's dividers.
- **Acceptance:** (1) The composition root's workspace factory creates a new `WorkspaceLayoutViewModel` per workspace
  over the shared settings store. (2) Resizing in one window leaves another's sizes unchanged.
- **Source:** user decision 2026-10-30 (multi-window), ADR 0023; `App/Composition/AppEnvironment.swift`.
- **Verification hint:** `AppEnvironmentIsolationTests.swift::eachProjectWindowGetsItsOwnWorkspaceAndLayout`;
  `WorkspaceRegistryTests.swift::closeSavesThatWindowsLayout`.

### FR-LAY-07 · Tool windows: shown or hidden, editor full size
- **Statement:** Files and Changes (the sidebar's two segments, one column sharing one width) and the
  Terminal (the bottom panel) shall be tool windows that can each be shown or hidden (`ToolWindowsViewModel`). With the
  sidebar hidden there is no sidebar column and no divider, and the editor tab strip starts after the traffic lights
  (without a rail they sit over the editor panel's top row; when the rail puts the panel's edge after the close
  button, the panels move right so the panel starts at least `Layout.windowButtonsPanelGap` (12 pt, wider than the
  9 pt between the buttons) after the zoom button, in every theme and text size, editor or empty state; brief 43 A7);
  with the terminal hidden there is no bottom panel and no divider. With every tool window hidden the editor takes the
  whole content area under the main column's top row. Hiding never stores a pane size; showing again restores the
  stored sidebar width and terminal height. A tab the user opens (⌘T, Open Terminal Here) shows a hidden terminal; the
  panel's own first tab does not. Segment clicks and Reveal in File Tree show their tool window. Find in Files is not
  a tool window since step 25 round C2: it opens a popup (FR-SEARCH-14) and shows no sidebar segment. Two buttons hide
  the terminal with one click, whoever has the keyboard: a toggle at the trailing end of the editor area's top row (on
  while the panel shows, there in both states and with no file open, only in the right one of split panes) and Hide
  Terminal in the panel's header after Maximize. After a hide the keyboard goes to the editor, else to the shown sidebar
  tool window; from Maximize Terminal the layout is restored without the panel. One click on the toggle shows the panel
  and focuses the terminal. Both tooltips name the Terminal key. The Tabs layout has no panel and neither button.
- **Rationale:** Brief 25 round B items 1, 4, 5, 7 (IntelliJ tool windows); round C2 item 2 (Search segment removed);
  brief TERMHIDE (ADR 2026-12-08 terminal-panel-buttons).
- **Acceptance:** As stated; hosted layout tests at the default and the minimum window size.
- **Source:** `App/ViewModels/Window/ToolWindows/ToolWindowsViewModel.swift`, `App/Views/Window/Workspace/WorkspaceSplitView.swift`,
  `App/Views/Window/Workspace/WorkspaceSplitCoordinator.swift`, `App/Views/Window/Workspace/WorkspaceView.swift`; ADR 0033;
  `App/Views/Terminal/TerminalPanelToggleButton.swift`, `App/Views/Terminal/TerminalHideButton.swift`.
- **Verification hint:** `TerminalPanelButtonsTests.swift`, `TerminalPanelButtonsHostedTests.swift` (all), live-check
  steps `termhide/*`; `ToolWindowsLayoutTests.swift` (all); `SidebarHiddenMainLayoutTests.swift` (all),
  `SidebarHiddenWindowButtonsGapTests.swift` (all, window frames); `MinimumWindowLayoutTests.swift::
  tabStripAndBannersStayInsideTheWindowWithToolWindowsHidden`; `WorkspaceSplitCoordinatorVisibilityTests.swift` (all);
  `ToolWindowsWorkspaceTests.swift::choosingASegmentShowsItsToolWindowWithoutAFocusRequest`,
  `::findInFilesOpensThePopupAndFocusesItWithoutShowingTheSidebar`, `::revealInFileTreeShowsTheHiddenFilesToolWindow`,
  `::aTabTheUserOpensShowsAndFocusesTheHiddenTerminal`; `SidebarTabPickerTests.swift` (two segments); renders
  `k-toolwindows-hidden-{light,dark}.png`, `k-sidebar-no-search-{light,dark}.png`. Live: pending.

### FR-LAY-08 · Persisted tool window state
- **Statement:** Kite shall persist whether the sidebar is shown, which sidebar tool window it shows, and whether the
  terminal is shown (`toolWindows.sidebarVisible`, `toolWindows.sidebarTab`, `toolWindows.terminalVisible`), written at
  every change and read when a project window opens (app-wide, like the pane sizes of FR-LAY-06). A stored "search"
  segment from before step 25 round C2 reads as Files.
- **Rationale:** Brief 25 round B item 4.
- **Acceptance:** A new window reads the state the last change stored.
- **Source:** `App/Settings/AppSettings.swift`, `App/ViewModels/Window/ToolWindows/ToolWindowsViewModel.swift`.
- **Verification hint:** `ToolWindowsViewModelTests.swift::shownStateIsStoredAndReadByTheNextWindow`;
  `UserDefaultsSettingsStoreTests.swift::aStoredSearchSidebarTabReadsAsFiles`. Real relaunch:
  pending.

### FR-LAY-09 · Maximize Terminal
- **Statement:** One toggle, Maximize Terminal, shall give the terminal panel the whole content area of its project
  window: the project rail column, the sidebar (Files / Changes) and the editor's main pane (tab band, path bar,
  banner, main view) are hidden; the window chrome (traffic lights) and the terminal header with its tabs stay, the
  header starting after the traffic lights in the title row. A hidden terminal is shown. The same toggle restores the
  layout it replaced exactly (sidebar shown, its segment, terminal shown, focus owner); pane sizes are never changed
  or stored while maximized, and maximizing writes none of the FR-LAY-08 keys, so other windows are unaffected.
  Reachable from View > Tool Windows > Maximize Terminal (after Terminal and a divider; checked while maximized;
  disabled without a key project window; found by Search Everywhere's Actions), its key (JetBrains ⇧⌘', Kite classic
  ⇧⌘↩), the terminal header's button after New Tab / New AI Session (pressed look, tooltip "Maximize Terminal (key)" /
  "Restore Layout (key)", VoiceOver "Maximize Terminal" with the selected trait), and a double click on the editor /
  terminal divider. Maximizing focuses the active terminal tab; restoring focuses what had focus before (an editor
  tab, Files, Changes or the terminal), else the terminal. While maximized nothing opens hidden: the editor-open path
  (`select`, so Quick Open, Recent Files, Find in Files results, Search Everywhere, terminal file links), opening a
  file permanently, a change's diff, Go to Line, Reveal in File Tree, the Files / Changes / Search tool window keys,
  the branch popup, Commit… and the discard card restore the layout first; the Terminal key restores and keeps the
  terminal shown and focused. A new terminal tab and closing the last tab keep the maximize. Per project, across
  relaunch: `toolWindows.terminalMaximized` lists the canonical project URLs; a window opening a listed project opens
  maximized over the stored layout, the terminal focused. macOS full screen is independent of it. While maximized the
  rail is hidden, so when another project of the same window has a bell mark the header shows a 24 pt bell button
  (`AccentText`) right after Hide Terminal, for the first such project in rail order (tooltip and VoiceOver
  "Terminal bell in <project>"); clicking it makes that project active, as its rail tile does; it disappears when no
  other project of the window has a mark. Maximize is per project: switching to another project and back keeps it.
- **Rationale:** Brief 42 A (user, 2026-11-11: mostly terminal work).
- **Acceptance:** As stated; hosted tests; renders at minimum width and 1600 pt.
- **Source:** `App/ViewModels/Window/ToolWindows/ToolWindowsViewModel+Maximize.swift`, `App/Models/Terminal/TerminalMaximizeSnapshot.swift`,
  `App/Views/Window/Workspace/WorkspaceSplitCoordinator.swift`, `App/Views/Window/Workspace/LayoutNotifyingSplitView.swift`,
  `App/Views/Terminal/TerminalMaximizeButton.swift`, `App/Commands/ToolWindowCommands.swift`,
  `App/Models/Terminal/Attention/TerminalBellJump.swift`, `App/Views/Terminal/TerminalBellJumpButton.swift`,
  `App/Views/Window/ProjectWindowHooks+MaximizedBell.swift`.
- **Verification hint:** `TerminalMaximizeViewModelTests.swift` (all), `TerminalMaximizeWorkspaceTests.swift` (all),
  `TerminalMaximizeSplitTests.swift` (all), `TerminalMaximizeButtonTests.swift` (all),
  `TerminalMaximizeKeymapTests.swift` (all), `KeymapMenuLiveTests+MaximizeTerminal.swift` (all),
  `TerminalBellJumpTests.swift` (all), `ProjectWindowSwitchMaximizeHostedTests.swift` (all); renders
  `TerminalMaximizeSnapshotTests` (`max-<normal|maximized>-<min|1600>-<size>-<en|vi>-<light|dark>.png`,
  `max-bell-<medium|extraLarge>-<light|dark>.png`). Live (full
  screen in both orders, real focus moves): pending.

---

## TREE — File tree

### FR-TREE-01 · Lazy loading
- **Statement:** Kite shall list the project root when the project opens, and list a folder only when it is first
  expanded. Each listing covers exactly one level and never recurses. Collapsing a folder keeps its children, so
  expanding it again does not list it again. A folder opens and closes by its arrow, a double click on its row, or →
  and ← on the selected row; ← on a file or a closed folder selects the folder it is in (FIXBASICS, 2026-12-09:
  `FileTreeOutlineTests`).
- **Rationale:** `CLAUDE.md §7`: "lazy loading per folder; handles 50k files".
- **Acceptance:** (1) Opening a project lists only the root. (2) The first expand lists that folder once. (3)
  Collapse and expand do not list it again. (4) The lister returns one level only.
- **Source:** `CLAUDE.md §7`; PROMPT "Scope — IN" 4; `App/ViewModels/Files/FileTreeViewModel.swift`.
- **Verification hint:** `FileTreeViewModelTests.swift::rootLoadsOnOpenInListerOrder`,
  `::expandingListsTheFolderOnceAndCollapseKeepsIt`; `FileManagerDirectoryListerTests.swift::listsOneLevelOnly`.

### FR-TREE-02 · Sorting
- **Statement:** Kite shall sort each folder's entries with folders first, then by a Finder-like name comparison
  (case-insensitive, numeric, width-insensitive) in the user's locale. Ties are broken by plain string order, so the
  order is deterministic.
- **Rationale:** PROMPT: "sorted (folders first, case-insensitive)".
- **Acceptance:** (1) Directories come before files. (2) `file2` comes before `file10`. (3) Upper and lower case
  sort together. (4) The collation follows the injected locale; for example, `sv_SE` sorts `Ärger` after `Zebra`.
- **Source:** PROMPT "Scope — IN" 4; DECISIONS 2026-10-29 "Step 5 FileSystemKit accepted";
  `Packages/FileSystemKit/Sources/FileSystemKit/FileManagerDirectoryLister.swift`.
- **Verification hint:** `FileManagerDirectoryListerTests.swift::sortsDirectoriesFirstThenFinderOrder`,
  `::collationFollowsTheInjectedLocale`.

### FR-TREE-03 · Hidden files toggle
- **Statement:** Kite shall hide hidden entries (names starting with `.`, or entries with the hidden file flag)
  unless "Show hidden files" is on. The toggle is off by default and persisted (`fileTree.showHiddenFiles`).
  Changing it lists every loaded folder again and keeps the expansion.
- **Rationale:** PROMPT: "hidden files toggle".
- **Acceptance:** (1) The lister includes hidden entries only when `ListingOptions.includeHidden` is set. (2)
  Toggling persists the value and lists only the already-loaded folders again. (3) Expanded folders stay expanded.
- **Source:** PROMPT "Scope — IN" 4; `App/Views/FileTreeOptionsBar.swift`.
- **Verification hint:** `FileManagerDirectoryListerTests.swift::hiddenEntriesFollowTheOption`;
  `FileTreeViewModelTests.swift::hiddenToggleReloadsOnlyLoadedFoldersAndKeepsExpansion`.

### FR-TREE-04 · `.gitignore` toggle
- **Statement:** Kite shall hide the entries that the repository's ignore rules exclude while "Respect .gitignore"
  is on. The toggle is on by default and persisted (`fileTree.respectGitignore`). Ignore decisions come from
  `git check-ignore -z --stdin`; tracked files are never hidden. Outside a repository, or when git is unavailable,
  the toggle is disabled and no check runs. If the check fails, the folder is shown unfiltered and the error goes
  to the banner.
- **Rationale:** `CLAUDE.md §7` ("respects .gitignore filter toggle"); DECISIONS 2026-10-28 "Project structure".
- **Acceptance:** (1) With the toggle on in a repository, ignored paths are not shown. (2) Toggling it lists the
  loaded folders again. (3) Not a repository: the toggle is disabled and the checker is never called. (4) Ignore
  rules cover patterns, directories, negation, nesting and tracked files.
- **Source:** `CLAUDE.md §7`; DECISIONS 2026-10-28 "Project structure", 2026-10-29 "Step 4 GitKit service accepted".
- **Verification hint:** `FileTreeViewModelTests.swift::ignoredPathsFromTheCheckerAreDropped`;
  `WorkspaceViewModelTests.swift::repositoryRootEnablesGitignoreFiltering`, `::nonRepositoryDisablesGitignoreAndNeverCallsTheChecker`;
  `WorkspaceLiveUpdateTests.swift::ignoredDirectoryIsHiddenWhileTheToggleIsOn`;
  `CLIIgnoreCheckerTests.swift::patternsDirectoriesNegationNestingAndTrackedFiles`. No test found for "check failure
  shows the folder unfiltered".

### FR-TREE-05 · Symlinks and packages
- **Statement:** Kite shall list symlinks once. Its type follows the link target (a broken link counts as a file).
  A link to a folder shows and opens as a folder (FIXBASICS, 2026-12-09), except a link to the folder that holds it
  or one above, which stays a leaf. Packages (for example `.app`) are shown as leaves.
- **Rationale:** A linked folder is browsed like any folder; no symlink loops; bundles are not browsed.
- **Acceptance:** `FileNode.isExpandable` is true for a directory or a link to one: not a package, not a link to its
  own folder or one above (`FileNode.isLinkToItsOwnFolder`).
- **Source:** as built (`Packages/CoreKit/Sources/CoreKit/FileNode.swift`, `FileManagerDirectoryLister.swift`).
- **Verification hint:** `DirectoryListerSpecialEntryTests.swift::symlinksAreListedOnceAndOnlyALinkToAnotherFolderExpands`,
  `::brokenSymlinkIsListedAsNonDirectory`, `::packageIsALeaf`; `FileNodeTests.swift::plainDirectoryIsExpandable`,
  `::packageIsNotExpandable`, `::symlinkToDirectoryIsExpandableUnlessItHoldsTheLink`.

### FR-TREE-06 · Selection opens the file or shows its info
- **Statement:** When an item is selected in the tree (or a row in the Changes list), Kite shall show it in the main
  area: a text file opens in the editor (FR-EDIT-01); a folder, a binary or too-large file shows its details (name,
  path, size for files, modification date and kind, formatted for the user's locale), the last two with a notice
  (FR-EDIT-02). With nothing selected, the main area shows the project summary (name and path). The details of an
  open text file are in the editor header's Info popover. One click on a tree or Changes row selects it, also the
  click that brings the window back from another app (UX1-12, macOS 15 and later; on macOS 14 that click only
  activates the window); the rows' double-click gesture does not hold a single click back (UX1-14: the selection
  comes in about 45 ms in a hosted window, far under the double-click interval). A tree row's tooltip (its name) shows
  only while the name is truncated (UX1-15).
- **Rationale:** PROMPT: "No editor yet (selecting a file only shows its path/info)", changed by the user on
  2026-10-30 (DECISIONS "Scope added by the user": a code viewer/editor).
- **Acceptance:** (1) Selecting a text file opens it in the editor; a folder shows its details without size. (2)
  Selecting a file shows its size and modification date (Get Info, or the Info popover). (3) A failed read shows the
  banner, and the main area falls back to the summary. (4) A slower read for an older selection never overwrites a
  newer one.
- **Source:** PROMPT "Goal of Phase 1"; DECISIONS 2026-10-30; `App/ViewModels/Editor/EditorTabsViewModel.swift`,
  `App/ViewModels/Files/FileDetailViewModel.swift`, `App/Models/Files/FileDetail.swift`.
- **Verification hint:** `WorkspaceViewModelTests.swift::selectingAFileShowsItsDetails`, `::unreadableSelectionGoesToTheBanner`;
  `EditorViewModelTests.swift::textFileOpensWithItsLanguageFormatAndFingerprint`, `::folderShowsGetInfoWithoutNoticeOrBanner`,
  `::staleLoadNeverReplacesANewerSelection`, `::loadErrorGoesToTheBanner`;
  `FileManagerFileInfoProviderTests.swift::readsSizeAndModificationDateOfAFile`, `::folderIsReportedAsDirectory`,
  `::missingFileIsUnreadable`; first click and click latency: `FirstClickChromeHostedTests.swift::aTreeRowTakesTheFirstClickAndSelects`,
  `::aChangesRowTakesTheFirstClickAndSelects`, `::aRailTileTakesTheFirstClick`, `ListRowClickLatencyHostedTests.swift` (all);
  tooltip: `ListRowTooltipTests.swift::aTreeRowShowsItsNameOnlyWhileTruncated`.

### FR-TREE-07 · Live updates, debounced, affected folders only
- **Statement:** Kite shall watch the project with FSEvents and apply changes after a trailing debounce of
  `Timing.fileEventDebounce` (200 ms), capped at `FileSystemTiming.maxCoalescingDelay` (800 ms) from the first
  pending event. Only the loaded folders named by an event are listed again, and those whose first listing is still
  running (it may have read the folder before the change). An event that requires a rescan lists all of them again.
  Events that arrive while one is being applied are applied together, so a slow refresh builds no queue. Expansion is
  kept.
- **Rationale:** `CLAUDE.md §7` ("FSEvents changes debounced, refresh only affected subtrees"); PROMPT acceptance
  ("within ~1s, without full reloads").
- **Acceptance:** (1) A create, delete or rename in a folder reports that folder (for delete and rename, the parent).
  (2) A burst of writes yields one debounced event. (3) An event for a folder that is not loaded lists nothing. (4)
  An event URL with a trailing `/` matches the folder. (5) A rescan lists each loaded folder once. (6) Create, rename
  and delete appear in the tree within 1 s (see NFR-PERF-03).
- **Source:** `CLAUDE.md §7`; PROMPT "Scope — IN" 4 and "Acceptance criteria"; DECISIONS 2026-10-29 "Step 5 FileSystemKit accepted".
- **Verification hint:** `FSEventsFileWatcherTests.swift::createInSubdirectoryReportsSubdirectory`, `::deleteReportsParentDirectory`,
  `::renameReportsParentDirectory`; `WatchSessionDebounceTests.swift::burstWithinTheIntervalIsOneBatchAndALaterBatchIsAnother`,
  `::continuousBatchesFlushAtTheMaximumCoalescingDelay` (manual clock, the 800 ms cap included);
  `FileTreeViewModelTests.swift::eventForOneLoadedFolderListsOnlyThatFolder`,
  `::eventForAFolderThatIsNotLoadedListsNothing`, `::eventURLWithTrailingSlashMatchesFolderWithout`,
  `::rescanListsEveryLoadedFolderOnceAndKeepsExpansion`; `FileTreeArrivalTests.swift` (all); `WorkspaceLiveUpdateTests.swift::createRenameDeleteShowInTreeAndGitWithinOneSecond`.

### FR-TREE-08 · Removed folders
- **Statement:** When a loaded folder disappears, Kite shall drop it from the tree, together with the expansion
  state and the loaded children of everything inside it. This is logged and shown without a banner.
- **Rationale:** Deleting or renaming a folder is normal and not an error (DECISIONS 2026-10-29 "Step 7b").
- **Acceptance:** (1) A subfolder that is missing from a new listing loses its state. (2) A `notFound` while
  listing a vanished subfolder does not set the banner.
- **Source:** DECISIONS 2026-10-29 "Step 7b file tree + git panel accepted".
- **Verification hint:** `FileTreeViewModelTests.swift::removedSubfolderDropsItsState`. The "no banner on notFound"
  branch has no dedicated test found.

### FR-TREE-09 · Listing errors
- **Statement:** When a folder cannot be listed (permission denied, read failure), Kite shall show the error in the
  banner, and the folder stays collapsed.
- **Rationale:** `CLAUDE.md §6`.
- **Acceptance:** (1) A failed listing sets the banner message. (2) The folder is not shown as expanded. (3) The
  lister maps errors to `FileSystemError` cases.
- **Source:** `CLAUDE.md §6`; `App/ViewModels/Files/FileTreeViewModel.swift`.
- **Verification hint:** `FileTreeViewModelTests.swift::listingErrorGoesToTheBannerAndTheFolderStaysCollapsed`;
  `FileManagerDirectoryListerTests.swift::permissionDenied`, `::missingPathIsNotFound`, `::regularFileIsNotADirectory`.

### FR-TREE-10 · Watcher failure
- **Statement:** If watching the project cannot start, Kite shall report the error in the banner. The tree still
  loads, without live updates. The banner reads "Changes in “<path>” can’t be watched." (VI "Không thể theo dõi thay
  đổi trong “<path>”."), the path as everywhere else in the app (`Project.displayPath`: `~` for the home folder, no
  trailing slash), worded in the window's language; a gone folder keeps the file system's own message. The quoted
  path is never split across lines: when the banner wraps, the path moves to the next line as a whole (it is glued
  with word joiners, `LineBreakGlue`). A "Retry" button (VI "Thử lại") next to × starts the watcher again: if it
  fails again the banner stays (reported again) and nothing is listed; if it starts, the banner goes (a later,
  unrelated error stays), the new stream's events are applied until the project closes, and everything catches up
  with the changes made while nothing watched, as after dropped events: the tree lists its loaded folders again,
  the version control status refreshes, the Quick Open index rebuilds and the open files check the disk.
- **Rationale:** A missing live update must not block browsing; brief 43 A5 (trailing slash, no `~`, no way to try
  again); brief 43 Peer 5 items 1, 6 (path split after "“/" in Vietnamese; files created while unwatched did not
  show after Retry).
- **Acceptance:** (1) `FileWatcher.events` throws `.watchFailed`, `.notFound` or `.notADirectory`. (2) The banner
  shows the error, with Retry. (3) The root is still listed. (4) Path formatting and Retry as stated, EN and VI.
  (5) At the minimum window, every UI text size, EN and VI, with and without the rail, no line of the banner starts
  inside the quoted path. (6) A file created while unwatched is in the tree right after a Retry that works.
- **Source:** `CLAUDE.md §6`; `App/ViewModels/Window/Workspace/WorkspaceViewModel+FileEvents.swift` `startWatching()`,
  `retryWatching()`, `bannerMessage(bundle:locale:)`; `App/Models/Files/WatchFailure.swift` (`bannerText`),
  `App/Models/Shared/LineBreakGlue.swift`;
  `App/ViewModels/Window/Workspace/WorkspaceErrorReporter.swift`; `App/Views/Shared/Notices/ErrorBannerView.swift`.
- **Verification hint:** `WorkspaceViewModelTests.swift::watcherFailureGoesToTheBannerAndTheTreeStillLoads`;
  `WatchFailureRetryTests.swift` (all; `::retryThatWorksListsTheTreeAgain`); `WatchBannerPathWrapTests.swift`
  (all: the drawn banner's lines, and the unglued control); `FSEventsFileWatcherTests.swift::missingRootThrowsNotFound`,
  `::fileRootThrowsNotADirectory`; renders `mw-*-min-vi-*` (banner with Retry, VI), `f12-minimumUnderBanner-*`.

### FR-TREE-11 · Empty folder
- **Statement:** Kite shall show "This folder is empty." when the project root has no visible entries.
- **Rationale:** An empty tree should not look broken.
- **Acceptance:** The root is loaded with no children, and the empty text is shown.
- **Source:** as built (`App/Views/Files/FileTreeView.swift`, key `tree.empty`).
- **Verification hint:** `FileManagerDirectoryListerTests.swift::emptyDirectoryListsNothing`; the view: manual.

### FR-TREE-12 · Git noise filtering in events
- **Statement:** Kite's watcher shall drop events that come only from `.git/objects` and similar noise. It flags git
  metadata changes (`.git/HEAD`, `.git/index`, refs) as `gitMetadataChanged`, and noise never hides real changes in
  the same batch.
- **Rationale:** Every `git` command writes objects; those writes must not reload the tree.
- **Acceptance:** (1) A batch with only noise yields no event. (2) A metadata path sets the flag. (3) A mixed batch
  still reports the real directories.
- **Source:** `docs/slp/STATE.md` (watcher design choice); `Packages/FileSystemKit/Sources/FileSystemKit/PathCoalescer.swift`.
- **Verification hint:** `PathCoalescerTests.swift::gitNoiseOnlyGivesNoEvent`, `::gitMetadataSetsFlag`,
  `::noiseDoesNotHideRealChanges`, `::otherGitPathsAreNormal`.

### FR-TREE-13 · File context menu
- **Statement:** Kite shall open a context menu on a right-click in the Files tab: on a row for that item, on the
  empty area for the project root. Its items, in order and grouped by dividers: New File…, New Folder… | Reveal in
  Finder, Open with Default App, Quick Look (FR-TREE-29), Open Terminal Here | Copy (⌘C), Paste (⌘V), Duplicate (⌘D) (FR-TREE-27, TREEMENU) |
  Copy Path, Copy Relative Path | Rename… | Move to Trash (⌘⌫ shown). There is no double-click action (reserved for the editor).
- **Rationale:** DECISIONS 2026-10-30 "Scope added by the user".
- **Acceptance:** (1) The menu model lists these items in this order and sections for every tree target. (2) The
  tree list uses `contextMenu(forSelectionType: URL.self)`: a row click gives that row, an empty-area click gives the
  root. (3) Titles come from `Workspace.xcstrings` in EN + VI.
- **Source:** DECISIONS 2026-10-30; `App/Models/Files/FileContextMenu.swift`, `App/Views/Files/FileTreeView.swift`,
  `App/Views/Files/FileContextMenuContent.swift`.
- **Verification hint:** `FileContextMenuTests.swift::folderEnablesEverythingAndTargetsItself`,
  `::backgroundIsTheProjectRootWithItsLimitsShownDisabled`; `WorkspaceLocalizationTests.swift::everyEnglishKeyExistsInVietnamese`;
  the right-click itself: manual (pending).

### FR-TREE-14 · Menu targets and enablement
- **Statement:** Kite shall enable the context menu items per target: a folder enables everything and New File/New
  Folder/Open Terminal Here act in the folder; a file, package or symlink (never followed, also a link to a folder
  that the tree opens since FIXBASICS: `FileNode.isActionFolder`) enables everything and they act in its parent; the empty area (project root) enables only New File, New Folder, Open Terminal Here, Reveal
  in Finder, Paste and Copy Path, and shows the other items disabled. Paste is disabled on every target while the
  clipboard holds no files. Open Terminal Here is disabled while no terminal tab can
  be opened.
- **Rationale:** DECISIONS 2026-10-30; design choice (brief 14): packages and symlinks behave as files; the root's
  limits stay visible.
- **Acceptance:** As in the statement, for folder, file, package, symlink and background targets.
- **Source:** `App/Models/Files/FileContextMenu.swift`.
- **Verification hint:** `FileContextMenuTests.swift::folderEnablesEverythingAndTargetsItself`,
  `::fileLikeItemsEnableEverythingAndTargetTheParent`, `::backgroundIsTheProjectRootWithItsLimitsShownDisabled`,
  `::terminalIsDisabledWhenNoTabCanOpen`.

### FR-TREE-15 · Changes row context menu (read-only)
- **Statement:** Kite shall offer on each Changes row only Reveal in Finder, Open with Default App, Open Terminal Here
  (the file's folder), Copy Path and Copy Relative Path. No New, Rename or Trash (the panel stays read-only,
  FR-GIT-12). The row's file is the repository root plus its path. Reveal, Open and Terminal are disabled when the
  file is deleted in the working tree; Copy Relative Path is disabled when the file lies outside the project folder.
- **Rationale:** DECISIONS 2026-10-30; FR-GIT-12.
- **Acceptance:** As in the statement.
- **Source:** `App/Models/Files/FileContextMenu.swift`, `App/ViewModels/Files/FileTreeActionsViewModel.swift` (`changeTarget`),
  `App/Models/Git/Changes/GitChangeRow.swift` (`isMissingFromWorktree`), `App/Views/Git/Changes/GitPanelView.swift`.
- **Verification hint:** `FileContextMenuTests.swift::existingChangeIsReadOnlyWithEverythingEnabled`,
  `::deletedChangeDisablesRevealOpenAndTerminal`, `::changeOutsideTheProjectDisablesCopyRelativePath`;
  `FileTreeActionsAdapterTests.swift::changeRowTargetIsTheRepositoryRootPlusItsPath`, `::deletedChangesAreMissingFromTheWorktree`.

### FR-TREE-16 · New File… and New Folder…
- **Statement:** Kite shall create an empty file or folder with the name typed in the name sheet, inside the target
  folder, never overwriting an existing item. The tree lists the parent at once (without waiting for the file system
  event), expands its ancestors, and selects the new item.
- **Rationale:** DECISIONS 2026-10-30; `CLAUDE.md §5` (nothing destructive without confirmation).
- **Acceptance:** (1) A file is created with exclusive creation and a folder without intermediate folders. (2) An
  existing name gives `nameTaken` and leaves the existing item untouched. (3) After success the parent is listed and
  the new URL selected. (4) A failure goes to the banner.
- **Source:** `Packages/FileSystemKit/Sources/FileSystemKit/FileManagerFileOperator.swift`,
  `App/ViewModels/Files/FileTreeActionsViewModel.swift`, `App/ViewModels/Files/FileTreeViewModel.swift` (`reveal`).
- **Verification hint:** `FileManagerFileOperatorTests.swift::createsAnEmptyFileAndAFolder`,
  `::createFileOverAnExistingFileIsNameTakenAndKeepsItsContent`, `::createFolderOverAnExistingItemIsNameTaken`;
  `FileTreeActionsNameSheetTests.swift::newFileInAFolderCreatesListsTheFolderAndSelectsTheFile`,
  `::newFolderOnAFileCreatesInItsParent`, `::serviceFailureShowsTheBannerAndClosesTheSheet`;
  `FileTreeRevealTests.swift::revealExpandsAndListsEveryCollapsedAncestor`.

### FR-TREE-17 · Rename…
- **Statement:** Kite shall rename an item in place with the name typed in the name sheet (prefilled with the current
  name). Renaming onto an existing item fails with `nameTaken`, except a case-only rename of the same item on a
  case-insensitive volume. A symlink is renamed itself, never its target. The renamed item becomes the selection.
- **Rationale:** DECISIONS 2026-10-30.
- **Acceptance:** As in the statement; the same name is a no-op.
- **Source:** `Packages/FileSystemKit/Sources/FileSystemKit/ItemRenamer.swift` (`renamex_np` with `RENAME_EXCL`),
  `App/ViewModels/Files/FileTreeActionsViewModel.swift`.
- **Verification hint:** `FileManagerFileOperatorTests.swift::renamesAFileKeepingItsContent`, `::renamesAFolder`,
  `::renameOntoAnExistingItemIsNameTakenAndChangesNothing`, `::caseOnlyRenameSucceeds`, `::sameNameRenameIsANoOp`,
  `::renamingASymlinkRenamesTheLinkNotItsTarget`; `FileTreeActionsNameSheetTests.swift::renameStartsWithTheCurrentNameAndSelectsTheRenamedItem`.

### FR-TREE-18 · Move to Trash with confirmation
- **Statement:** Kite shall move an item to the Trash only after the user confirms a dialog that names the item and
  says it can be restored from the Trash. It uses `FileManager.trashItem` only, never a permanent delete. A selection
  equal to or inside the trashed item is cleared.
- **Rationale:** `CLAUDE.md §5` (destructive operations only from an explicit user action with a confirmation
  dialog); DECISIONS 2026-10-30.
- **Acceptance:** (1) Requesting asks; nothing is trashed. (2) Cancel trashes nothing. (3) Confirm trashes once. (4)
  The service calls only the injected Trash call. (5) The trashed selection is cleared. (6) A failure goes to the
  banner.
- **Source:** `App/ViewModels/Files/FileTreeActionsViewModel.swift`, `App/Views/Files/FileActionsPresenter.swift`,
  `Packages/FileSystemKit/Sources/FileSystemKit/FileManagerFileOperator.swift`.
- **Verification hint:** `FileTreeActionsViewModelTests.swift::trashNeedsConfirmationAndCancelTrashesNothing`,
  `::confirmingTrashesOnceAndClearsTheTrashedSelection`, `::trashingAFolderClearsASelectionInsideIt`,
  `::trashFailureShowsTheBannerAndKeepsTheSelection`; `FileOperatorContainmentTests.swift::trashCallsTheTrasherWithTheItemAndNeverDeletes`,
  `::realTrashMovesTheItemAndTheTestRemovesIt`; the dialog itself: manual (pending).

### FR-TREE-19 · Operations stay inside the project
- **Statement:** Kite shall refuse to create, rename or trash anything whose folder lies outside the project root
  (`outsideProject`), and refuse to rename or trash the root itself (`projectRootNotModifiable`). Folders are compared
  by real paths (symlinks, `.` and `..` resolved) component by component; the item's own last component is not
  resolved.
- **Rationale:** Supervisor charter for step 14.
- **Acceptance:** A sibling folder, a folder sharing the root's name prefix, a `../` path and a symlinked folder inside
  the root that points outside are all refused; the root is refused.
- **Source:** `Packages/FileSystemKit/Sources/FileSystemKit/ProjectContainment.swift`.
- **Verification hint:** `FileOperatorContainmentTests.swift::creatingInASiblingFolderIsOutsideProject`,
  `::aFolderSharingTheRootsNamePrefixIsOutsideProject`, `::dotDotPathOutOfTheRootIsOutsideProject`,
  `::symlinkedFolderPointingOutsideIsOutsideProject`, `::renamingOrTrashingTheRootIsRefused`.

### FR-TREE-20 · Name validation
- **Statement:** Kite shall reject a new name that is empty or whitespace-only, `.` or `..`, contains `/`, `:` or NUL,
  or is longer than 255 UTF-8 bytes, and accept spaces, any Unicode and leading dots. The name sheet shows the reason
  live and keeps its default button disabled; the service applies the same rules (`FileNameValidator`, CoreKit).
- **Rationale:** DECISIONS 2026-10-30; file system limits.
- **Acceptance:** (1) The validator's rules as stated. (2) An invalid name keeps the sheet open with the message and
  never reaches the service. (3) The service rejects invalid names itself.
- **Source:** `Packages/CoreKit/Sources/CoreKit/FileNameValidator.swift`, `App/Models/Files/FileNamePrompt.swift`.
- **Verification hint:** `FileNameValidatorTests.swift::rejectsInvalidNames`, `::acceptsValidNames`,
  `::acceptsExactlyTheByteLimit`, `::rejectsOneByteOverTheLimit`, `::limitCountsUTF8BytesNotCharacters`;
  `FileTreeActionsNameSheetTests.swift::invalidNameKeepsTheSheetOpenWithAMessageAndCallsNothing`;
  `FileManagerFileOperatorTests.swift::invalidNameCreatesNothing`, `::renameWithAnInvalidNameChangesNothing`.

### FR-TREE-21 · Open Terminal Here
- **Statement:** Kite shall open and select a new terminal tab in the same window whose shell starts in the folder
  (or the file's parent folder). A restart of that tab keeps its folder. New tabs from ⌘T still start in the project
  root.
- **Rationale:** DECISIONS 2026-10-30.
- **Acceptance:** As in the statement.
- **Source:** `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel.swift` (`newTab(workingDirectory:)`), `App/ViewModels/Terminal/Tabs/TerminalTab.swift`,
  `App/Services/Terminal/TerminalConfigurationFactory.swift`.
- **Verification hint:** `FileTreeActionsAdapterTests.swift::openTerminalHereUsesTheFolderOrTheFilesParent`,
  `::restartKeepsTheTabsWorkingDirectory`, `::newTabWithoutAFolderStartsInTheProjectRoot`.

### FR-TREE-22 · Reveal, Open, Copy Path, Copy Relative Path
- **Statement:** Kite shall reveal the item in Finder (`NSWorkspace.activateFileViewerSelecting`), open it with its
  default app (`NSWorkspace.open`; a failure shows `FileActionError.openFailed` in the banner), and copy its absolute
  path (no trailing `/`) or its path relative to the project root (`/`-separated, no leading `./`) as plain text.
- **Rationale:** DECISIONS 2026-10-30; design choice (brief 14): relative to the project root, not the repository root.
- **Acceptance:** As in the statement.
- **Source:** `App/Services/Files/WorkspaceFileRevealer.swift`, `App/Services/Files/WorkspaceDefaultAppOpener.swift`,
  `App/Services/Shared/GeneralPasteboardWriter.swift`, `App/Models/Projects/ProjectRelativePath.swift`.
- **Verification hint:** `FileTreeActionsAdapterTests.swift::copyPathAndCopyRelativePathWriteTheExactStrings`,
  `::revealAndOpenCallTheAdaptersWithTheURL`, `::openFailureShowsTheBanner`;
  `FileContextMenuTests.swift::relativePathIsSlashSeparatedWithoutDotPrefix`. The real `NSWorkspace` / `NSPasteboard`
  adapters: manual (pending).

### FR-TREE-23 · Keyboard: the keymap's Rename key renames, ⌘⌫ moves to the Trash
- **Statement:** Kite shall start Rename… for the selected row when the active keymap preset's Rename key is pressed
  while the tree list has focus: ⇧F6 in the default JetBrains preset (ADR 0030; Return does nothing new there), Return
  in the presets that bind it (handled by the list, never a menu key equivalent, so the terminal keeps Return). File > Move to Trash (⌘⌫) asks to
  trash the selected row; it is enabled only while the tree list has focus, a row is selected and no terminal view
  has focus. Both are defined in `ShortcutRegistry`; their hints follow the preset ("⇧F6" or "↩", and "⌘⌫").
- **Rationale:** DECISIONS 2026-10-30; ADR 0030 kept by the PO 2026-12-18 (docs/decisions/2026-12/2026-12-18-tree-rename-key-follows-the-keymap.md); `CLAUDE.md §4` (one shortcut registry).
- **Acceptance:** As in the statement.
- **Source:** `App/Shortcuts/ShortcutRegistry.swift`, `App/Commands/FileCommands.swift`,
  `App/Commands/TrashCommandRouter.swift`, `App/Views/Files/FileTreeView.swift`.
- **Verification hint:** `TrashCommandRouterTests.swift::treeFocusWithSelectionEnables`, `::terminalFocusDisables`,
  `::noSelectionDisables`, `::noTreeFocusDisables`; `ShortcutDisplayTextTests.swift::moveToTrashReadsCommandDelete`,
  `::renameReadsReturnGlyph`; `ShortcutRegistryTests.swift::returnRenamesAndCommandDeleteTrashes`;
  `FileTreeActionsNameSheetTests.swift::returnRenamesTheSelectedRow`; `FileTreeActionsViewModelTests.swift::commandDeleteOnlyAsksForTheSelectedRow`.
  Live key handling (Return in the list, ⌘⌫ with terminal focus): manual (pending).

### FR-TREE-24 · Drop files from Finder: the target
- **Statement:** Kite shall accept files and folders dragged from another app over the Files tree and show where they
  would go: a folder row means that folder, a file row (also a package or a symlink) the folder that holds it, the empty
  area the project folder. The target folder's row and the rows inside it get an accent plate; for the project folder
  the whole tree gets a border. A collapsed folder opens after the drag rested on it for `Timing.treeSpringOpenDelay`
  (700 ms). Near the top or bottom edge the tree scrolls. A drag that started in Kite, or that may not be copied, is
  refused; a tree row dragged onto a terminal works as in FR-TERM-45. The tree's rows are dragged by the list's table:
  a row dragged and released inside the tree changes nothing, whatever its direction (no highlight stays, the next
  row drag and a right click work). A press on a row that is not selected selects that row and opens nothing; the click
  it ends as opens the file, and a drag carries that row's file (onto a terminal, the editor, Chat's composer, another
  app) while the editor keeps its file. A drag from a selected row keeps the selection, also of several rows.
- **Rationale:** PO 2026-12-08; ADR 2026-12-08 files-dropped-on-the-tree-are-copied; ADR 2026-12-19
  the-tree-s-table-drags-the-pressed-row; ADR 2026-12-24 a-press-selects-the-row-a-click-opens-it.
- **Acceptance:** As in the statement.
- **Source:** `App/Views/Files/TreeDropView.swift`, `App/Models/Files/TreeDropTarget.swift`,
  `App/ViewModels/Files/FileTreeDropViewModel.swift`, `App/Views/Files/TreeDropHighlight.swift`.
- **Verification hint:** `FileTreeDropTests.swift`, `TreeDropViewHostedTests.swift` (all), `TreeRowPressTests.swift`,
  `FileTreePressSelectionTests.swift`;
  real pointer: live-check steps `treefiles/h1-drop`, `h2-modes`, `h3-dark-vi`; the tree's own rows:
  `dropopen/h5-tree`, `h7-rowdrags`, `treemove/h1-rightfile`, `treemove/h2-chat`, `treemove/h3-straight`,
  `treemove/h4-finder`, `treemove/h5-modes`, `treemove/h6-unopened`.

### FR-TREE-25 · Drop files from Finder: the copy
- **Statement:** After a drop, once the drag has ended, Kite shall copy each item into the highlighted folder, off the
  main thread, and leave the source unchanged. A copy appears under its name only once it is complete. When the name is taken Kite asks Replace
  (the old item goes to the Trash, after the copy is complete), Keep Both (the next free name, "notes 2.txt") or Cancel
  (ends the drop), with "Apply to all" while more items follow. Kite never copies a folder into itself or a folder
  inside it, never replaces an item that holds the one being copied, and leaves an item dropped on its own folder as it
  is. Nothing is copied outside the project (FR-TREE-19).
- **Rationale:** As FR-TREE-24; `CLAUDE.md §5` (nothing destructive without a question).
- **Acceptance:** As in the statement.
- **Source:** `Packages/CoreKit/Sources/CoreKit/FileImporting.swift`,
  `Packages/FileSystemKit/Sources/FileSystemKit/FileManagerFileImporter.swift`, `App/Views/Files/FileImportDialog.swift`.
- **Verification hint:** `FileManagerFileImporterTests.swift`, `FileTreeDropTests.swift` (all).

### FR-TREE-26 · Drop files from Finder: the result
- **Statement:** After a drop Kite shall open the target folder and select the first copy that has a row. The banner
  says what the tree does not show: the first error and, for several items, how many were copied; a drop cancelled half
  way; and copies hidden by "Respect .gitignore" or "Show Hidden Files", with the option to change. Without an error the
  banner has the calm notice look. EN and VI.
- **Rationale:** As FR-TREE-24: a dropped file never vanishes without a word.
- **Acceptance:** As in the statement.
- **Source:** `App/Models/Files/FileImportReport.swift`, `App/ViewModels/Files/FileTreeViewModel+Hiding.swift`.
- **Verification hint:** `FileImportReportTests.swift`, `FileTreeDropTests.swift` (all).

### FR-TREE-27 · Copy, Paste and Duplicate of tree rows
- **Statement:** With the tree focused, Edit > Copy (⌘C) shall put the selected row's item on the clipboard as a file,
  Edit > Paste (⌘V) shall copy the clipboard's files (also a Finder Copy) into the selected folder (a selected file: its
  folder; no selection: the project root) through the drop's copy (FR-TREE-25, FR-TREE-26), and ⌘D shall duplicate the
  selected row beside itself. The row menu's Copy, Paste and Duplicate (FR-TREE-13) do the same on the clicked row
  (Paste into the clicked folder, a clicked file's folder, or the root for the empty area) and are enabled exactly when
  the keys work: Copy and Duplicate on a row, Paste while the clipboard holds files. An item pasted or duplicated into its own folder gets Finder's copy name ("notes
  copy.txt", then "notes copy 2.txt"; a folder "src copy"; VI "bản sao").
- **Rationale:** basics2 F17, F18 (BASICS3): the Mac's Finder keys did nothing in the tree.
- **Acceptance:** As in the statement; ⌘D is the tree's key in both presets (the Edit menu's Duplicate Line, same key,
  is disabled unless an editor has the keyboard).
- **Source:** `App/ViewModels/Files/FileTreeActionsViewModel+Clipboard.swift`,
  `Packages/FileSystemKit/Sources/FileSystemKit/DuplicateName.swift`.
- **Verification hint:** `FileTreeActionsClipboardTests.swift`, `FileManagerFileImporterDuplicateTests.swift`; live
  basics2/f04-tree2 F17, F18.

### FR-TREE-28 · Undo a rename in the tree
- **Statement:** After a rename in the tree (FR-TREE-17), Edit > Undo Rename (⌘Z while the tree has focus) shall rename
  the item back, with its open tabs following; Redo renames it again. Move to Trash is not undone here (Finder's Put
  Back is not offered).
- **Rationale:** basics2 F16 (BASICS3).
- **Acceptance:** As in the statement.
- **Source:** `App/ViewModels/Files/FileTreeActionsViewModel+Clipboard.swift`.
- **Verification hint:** `FileTreeActionsClipboardTests.swift`: `undoRenamesBackAndRedoRenamesAgain`; live
  basics2/f04-tree2 F16.

---

## EDIT — Editor

Added by the user on 2026-10-30 (DECISIONS "Scope added by the user"). Text files open in the main area in a native
code editor (EditorKit: `NSTextView`, no LSP). Disk I/O goes through `TextFileServicing` (ADR 0025).


### FR-TREE-29 · Quick Look from the tree
Space on the selected row of the focused tree shall show the item in the system's Quick Look panel (a folder too, as
Finder); Space again, Esc or the panel's close button shall close it. While the panel is open, ↑ and ↓ (typed in the
tree or in the panel) shall move the selection to the row above or below and the panel shall show it. The row menu
shall offer Quick Look after Open with Default App (disabled on the empty area). Space shall not open Quick Look while
the name sheet is open or within `Timing.treeTypeSelectWindow` of a letter typed in the list (type-select); Space in
the terminal or the editor is unchanged. The panel shall close when the tree goes away (window closed, other sidebar
tab), and the tree shall keep the keyboard after the panel closes. TREEQL, ADR 2026-12-15 tree-quick-look.
### FR-TREE-30 · Several rows selected in the tree
⌘-click shall add a row to the tree's selection or take it out, ⇧-click and ⇧↑/⇧↓ shall select the rows from the anchor
(the last row clicked alone or ⌘-clicked), and ⌘A in the focused tree shall select every visible row. A plain click
shall select one row and open it as before; several rows open nothing and the editor keeps the primary row's file
(the single-row keys → ←, Rename, Quick Look, ⌘↓ act on it). Rows that vanish on a refresh drop out; the selection is
not saved across relaunch (ADR 2026-12-19 tree-selection-not-saved). A right-click on a selected row shall open the menu
for all selected rows: Open with Default App, Copy (⌘C), Copy Path and Copy Relative Path (one line per item) and Move
to Trash act on all; New File, New Folder, Reveal in Finder, Quick Look, Open Terminal Here, Paste, Duplicate and
Rename are shown disabled. A right-click on a row outside several selected rows shall select that row first,
without opening it; a row selected but not opened (by its menu, or as the last of several rows) opens at its next plain
click. Move to Trash (menu, ⌘⌫, the keymap's trash key) shall ask ONE confirmation naming the count, and one Edit > Undo shall put
every trashed item back; an item whose old place is taken by something created since is not put back (a banner names
it, nothing is overwritten) and the rest are (ADR 2026-12-19 trash-undo-one-step). TREEMULTI-A.
### FR-EDIT-01 · Open a text file in the editor
- **Statement:** Selecting a text file in the tree or a Changes row shall open it in the main area's editor, directly
  under the editor tab strip (name and unsaved-changes dot in the tab; Info button with the Get Info block in a
  card under it at the strip's trailing end; no header row since step 21). Reselecting the open file keeps its buffer.
  The Get Info card is a non-activating panel (UX1-11): the editor keeps the keyboard while it shows; a click elsewhere
  closes it and still does what it does (one click places the caret); a click on Info while it shows, or Esc, closes
  it; it also closes when the window stops being key, when the window's keyboard moves to another view (a card
  opening, so the next Esc is the card's), and when its project is hidden by a switch (review A M3). Its Esc is only
  its own window's (review A m2).
- **Rationale:** User scope change 2026-10-30: "a native code editor".
- **Acceptance:** (1) A text file opens with its language, format (encoding, BOM, line endings) and fingerprint.
  (2) A Changes row opens the repository root + its path. (3) A stale load never replaces a newer selection. (4)
  Reselecting the open file keeps its buffer. (5) Load errors show in the banner.
- **Source:** DECISIONS 2026-10-30; `App/ViewModels/Editor/EditorViewModel.swift`, `EditorTabsViewModel.swift`,
  `App/Views/Editor/Tabs/EditorPaneView.swift`, `EditorInfoButton.swift`, `App/Views/Editor/Tabs/EditorTabBarView.swift`.
- **Verification hint:** `EditorViewModelTests.swift::textFileOpensWithItsLanguageFormatAndFingerprint`,
  `::staleLoadNeverReplacesANewerSelection`, `::reselectingTheOpenFileKeepsItsBuffer`, `::loadErrorGoesToTheBanner`;
  `EditorTabsWorkspaceTests.swift::changesRowURLIsTheRepositoryRootPlusItsPath`; Get Info card (UX1-11):
  `EditorInfoPanelTests.swift`, `ClickPanelEventRouteTests.swift`, `EditorInfoPanelProjectTests.swift` (review A M3);
  `TextFileServiceLoadTests.swift::loadsTextWithFormatAndFingerprint`; live (report 15 round D).

### FR-EDIT-02 · Files the editor does not show
- **Statement:** A binary file (BOM-less data with a NUL byte in the first 8 KiB, or invalid UTF-8) and a file over
  `Limits.maxLoadableFileSize` (20 MiB, not read) shall show Get Info with a notice bar; a file that no longer exists
  shows the "not found" notice only (no error banner); a folder shows Get Info. An image of a previewable format that
  decodes within its limits is shown instead (FR-EDIT-38); one that does not decode, or is over them, falls back to
  this.
- **Rationale:** `CLAUDE.md §7` (large files); binary content is not text.
- **Acceptance:** The notices "Binary file — not shown in the editor" / too large (with the limit) / not found; no
  banner for a missing file.
- **Source:** `App/Constants/Limits.swift`; `App/Models/Editor/EditorNotice.swift`; `TextFileDecoder`.
- **Verification hint:** `EditorViewModelTests.swift::binaryShowsTheNoticeAndGetInfo`,
  `::tooLargeShowsTheNoticeWithTheLoadLimit`, `::missingFileShowsTheNotFoundNoticeNotTheBanner`,
  `::folderShowsGetInfoWithoutNoticeOrBanner`; `EditorTabsWorkspaceTests.swift::selectingADeletedChangesRowShowsTheNotFoundNoticeNotTheBanner`;
  `TextFileServiceLoadTests.swift::binaryFileIsReportedWithItsSize`, `::fileOverLoadableLimitIsNotRead`;
  `TextFileDecoderTests.swift` (all).

### FR-EDIT-03 · Read-only files
- **Statement:** A file over `Limits.maxEditableFileSize` (2 MiB) shall open read-only and without syntax
  highlighting; a file without write permission shall open read-only. The header shows the reason.
- **Rationale:** `CLAUDE.md §7`: "Large files (> `Limits.maxEditableFileSize`) open read-only with a notice."
- **Acceptance:** Not editable, header notice, Save disabled.
- **Source:** `CLAUDE.md §7`; `Limits.textFiles`.
- **Verification hint:** `EditorViewModelTests.swift::tooLargeToEditOpensReadOnlyWithoutHighlighting`,
  `::notWritableOpensReadOnlyWithANotice`; `TextFileServiceLoadTests.swift::fileOverEditableLimitIsReadOnly`,
  `::fileWithoutWritePermissionIsReadOnly`; `EditorTextViewTests.swift::readOnlyViewRefusesEditsButAllowsSelection`.

### FR-EDIT-04 · Editing
- **Statement:** The editor shall support undo / redo, Return keeping the line's indentation, Tab / Shift-Tab
  (indent / outdent of a multi-line selection as one undo step; spaces or tabs as the document already uses), no
  smart quotes or other substitutions, the font from the terminal font setting, and the `editor.tabWidth` /
  `editor.wrapsLines` settings (soft wrap off by default; since step 44 the default of each tab, changed per tab with
  View > Soft Wrap, FR-EDIT-31; auto-close of brackets and quotes FR-EDIT-30, bracket matching FR-EDIT-29).
- **Rationale:** A light code editor for Claude Code users (`CLAUDE.md §1`).
- **Acceptance:** As listed, each by test.
- **Source:** `Packages/EditorKit/Sources/EditorKit/EditorTextView*.swift`, `IndentationDetector.swift`,
  `App/Settings/AppSettings.swift`.
- **Verification hint:** `EditorTextViewTests.swift::returnKeepsTheLineIndentation`,
  `::tabWithMultiLineSelectionIndentsAsOneUndoStep`, `::shiftTabOutdentsAsOneUndoStep`, `::quotesAreTypedVerbatim`,
  `::softWrapIsOffByDefault`, `::undoUsesTheBufferUndoManager`; `IndentationTests.swift` (all);
  `EditorViewModelTests.swift::configurationComesFromSettings`, `::editorSettingsDefaults`.

### FR-EDIT-05 · Save (⌘S) keeps the file's format
- **Statement:** File > Save (⌘S) shall write the buffer atomically in the file's own encoding, BOM and line endings
  (a mixed-ending file is written as is), keep its permissions, and write through a symlink to its target. A failed
  save shows the banner and keeps the document dirty. A deleted file cannot be saved (the editor never creates
  files). The optional clean-up on save (FR-EDIT-33, off by default) edits the buffer first and keeps this format.
- **Rationale:** Claude Code and git see exactly the user's edit, nothing else changes.
- **Acceptance:** As stated; no temporary file is left behind, also after a failure.
- **Source:** `FileManagerTextFileService`, `AtomicFileWriter`, `LineEndingConverter`; `App/Commands/EditorCommands.swift`.
- **Verification hint:** `TextFileServiceSaveTests.swift` (all); `LineEndingConverterTests.swift` (all);
  `EditorViewModelTests.swift::saveWritesTheBufferInTheSnapshotFormatAndMarksClean`,
  `::saveErrorGoesToTheBannerAndStaysDirty`, `::cleanDocumentIsNotSaved`; live ⌘S changed the file's bytes (report 15
  round D).

### FR-EDIT-06 · Unsaved-changes state
- **Statement:** While the document differs from the saved text, the header shall show a dot and the window's close
  button its edited dot (`NSWindow.isDocumentEdited`); undoing back to the saved text makes it clean again.
- **Rationale:** Standard macOS document behaviour.
- **Acceptance:** Dot and close-button state follow dirty / clean, including undo to the saved text.
- **Source:** `EditorBuffer`; `App/Views/Window/ProjectWindowObserver.swift`.
- **Verification hint:** `EditorBufferTests.swift::userEditMakesDirtyAndSaveMakesClean`,
  `::undoingBackToTheSavedTextIsClean`; `UnsavedChangesCloseTests.swift::documentEditedFollowsDirtyAndUndo`;
  `WindowCloseGuardTests.swift::observerViewInstallsTheGuardAndMirrorsDocumentEdited`; live: close button `AXEdited`
  true after typing, false after ⌘S (report 15 round D).

### FR-EDIT-07 · Confirm before unsaved changes are lost
- **Statement:** Closing a dirty editor tab, closing the window or quitting while tabs have unsaved changes, and moving
  to the Trash an item that is or contains a dirty tab's file shall ask Save / Don't Save / Cancel. One dirty file
  keeps the classic wording; several are asked about ONCE with the files listed and Save All. Cancel keeps
  everything; a failed save counts as Cancel and shows the banner. Quitting asks each dirty window in turn. Selecting
  another file never asks: the dirty file stays open in its tab (FR-EDIT-13).
- **Rationale:** No silent data loss.
- **Acceptance:** As stated, for the four triggers.
- **Source:** `EditorTabsViewModel+Closing.swift`, `EditorTabsViewModel+FileEvents.swift`, `UnsavedChangesPrompter`,
  `UnsavedChangesPrompt`, `WindowCloseGuard`, `TerminationGuard`, `KiteAppDelegate`; step 18 (editor tabs).
- **Verification hint:** `EditorTabsCloseTests.swift::dirtyCloseSaveWritesThenCloses`, `::dirtyCloseDontSaveClosesWithoutWriting`,
  `::dirtyCloseCancelKeepsTheTab`, `::dirtyCloseWithAFailedSaveKeepsTheTabAndShowsTheBanner`,
  `::closingAllAsksOnceListingEveryDirtyFile`, `::closingAllSaveAllSavesEachAndAFailureStops`;
  `EditorTabsWorkspaceTests.swift::switchingAwayFromADirtyDocumentKeepsItInItsTabWithoutAsking`;
  `UnsavedChangesCloseTests.swift` (all); `WindowCloseGuardTests.swift` (all);
  `FileTreeActionsOpenDocumentTests.swift::trashingTheOpenDirtyFileAsksAndCancelTrashesNothing`, `::failedSaveAbortsTheTrash`;
  `EditorTabsRestoreTests.swift::trashingAFolderAsksOnceAboutEveryDirtyTabInsideIt`. Live (single-editor version,
  report 15 round D): close button and ⌘Q dialogs; the several-files wording is not live-checked.

### FR-EDIT-08 · External changes
- **Statement:** When another program changes the open file (FS event for its folder, a rescan, or app activation),
  Kite shall reload it silently while clean; while dirty it shows "This file changed on disk." with Reload (take the
  disk copy) and Keep Mine (keep editing; the next save overwrites). A deleted file shows a notice, keeps the text
  and disables Save; a recreated file clears it. Kite's own save never triggers the banner.
- **Rationale:** Claude Code edits files constantly.
- **Acceptance:** As stated.
- **Source:** `App/ViewModels/Editor/EditorViewModel+DiskChanges.swift`; `FileFingerprint`.
- **Verification hint:** `EditorDiskChangeTests.swift` (all); `TextFileServiceFingerprintTests.swift` (all); live:
  silent reload while clean, banner + Keep Mine + Reload while dirty (report 15 round D).

### FR-EDIT-09 · Syntax highlighting
- **Statement:** The editor shall highlight Swift, JavaScript, TypeScript, JSON, YAML, Markdown, Python and shell
  (language from the file name / extension, then a `#!` shebang; otherwise plain text). An edit re-lexes from the
  edited line until the line state matches again; the first paint lexes only around the visible lines.
- **Rationale:** Readable code without an LSP (`CLAUDE.md §1` non-goals).
- **Acceptance:** Token roles at exact ranges per language; multi-line constructs (block comments, multi-line
  strings, fences) recolor following lines; highlighting never touches the undo stack or the change count.
- **Source:** `Packages/EditorKit/Sources/EditorKit/` (tokenizers, `SyntaxHighlighter`, `LineStateCache`).
- **Verification hint:** `SwiftTokenizerTests.swift`, `ScriptTokenizerTests.swift`, `DataFormatTokenizerTests.swift`,
  `MarkdownTokenizerTests.swift`, `TokenizerRobustnessTests.swift`, `SyntaxLanguageDetectionTests.swift`,
  `SyntaxHighlighterTests.swift` (all); `EditorViewModelTests.swift::shebangPicksTheLanguageOfAFileWithoutExtension`.

### FR-EDIT-10 · Find
- **Statement:** Edit > Find… (⌘F) shall show the editor's find bar (`NSTextView.usesFindBar`, the system find bar
  with next / previous and replace). Closing the bar (Escape, Done) gives the keyboard back to the editor with the
  found match still selected (FIXBASICS, 2026-12-09: `EditorFindBarEscapeTests`).
- **Rationale:** User scope change 2026-10-30 (find).
- **Acceptance:** With the editor focused, ⌘F shows the find bar (FR-KEY-07).
- **Source:** `EditorViewFactory` (`usesFindBar = true`); `App/Commands/EditorCommands.swift`, `TextFinderCommand.swift`.
- **Verification hint:** `EditorTextViewTests.swift::substitutionsAndCheckersAreOffAndFindBarIsOn`;
  `TextFinderCommandTests.swift::showsTheFindBarOfTheFocusedEditor`; live ⌘F (report 15 round D). Find next /
  replace are the system find bar's own behaviour (not tested by Kite).

### FR-EDIT-11 · Line numbers and current line
- **Statement:** The editor shall show line numbers in a gutter (width growing with the digit count; the caret's line
  number in bold) and a current-line band across the view while there is no selection.
- **Rationale:** Orientation in code.
- **Acceptance:** As stated; the gutter never paints over the text.
- **Source:** `LineNumberGutterView`, `EditorTextView+CurrentLine.swift`.
- **Verification hint:** `LineNumberGutterTests.swift` (all); `EditorTextViewTests.swift::currentLineBandSpansTheViewWidthOnlyWithoutSelection`.

### FR-EDIT-12 · Editor colours follow the app theme
- **Statement:** The editor's colours shall come from the window's app theme (`AppSettings.appTheme`, not the
  terminal theme) in the current appearance, never from the terminal theme or its ANSI slots (ADR 0029): background
  and gutter from `ContentBackground`, foreground / punctuation / current line number from `Label`, line numbers from
  `SecondaryLabel`, the current line from `AccentSoft`, the selection from `EditorSelection`, the insertion point
  from `AccentColor`, and keyword / string / type / function / number / comment from the theme's `SyntaxKeyword`,
  `SyntaxString`, `SyntaxType`, `SyntaxFunction`, `SyntaxNumber`, `SyntaxComment` tokens (`EditorPaletteMapping`).
- **Rationale:** One look per window; readable syntax colours at the text target instead of the terminal's 7:1 ANSI
  rule; `CLAUDE.md §4` (asset colours only, light and dark); ADR 0024, ADR 0029.
- **Acceptance:** Every role maps to the named token of the app theme in all 6 themes × light / dark; no syntax role
  equals an ANSI slot; comments differ from the foreground by a luminance ratio ≥ 2.0; contrast per NFR-UI-04.
- **Source:** `App/Models/Editor/EditorPaletteMapping.swift`; `docs/design/themes/themes.py` + `surfaces.py` → `themes.json`
  (`Syntax*`, `EditorSelection`).
- **Verification hint:** `EditorPaletteTests.swift::rolesComeFromTheAppThemesEditorTokens`,
  `::editorPaletteIsDecoupledFromTheTerminal`, `::commentsUseTheSyntaxCommentTokenAndStandApartFromCode`,
  `::followsTheAppThemeNotTheDefault`, `::lightAndDarkDiffer`; renders `r6ws-*` (report 27).

### FR-EDIT-13 · Editor tabs and the preview tab
- **Statement:** Files shall open as tabs in the main column's top row (level with the traffic lights), one
  `EditorViewModel` per tab. By default a single click in the tree, the Changes list or on a search result opens the
  file in its own permanent tab (an open file is only focused; a restored preview tab is pinned by its next click).
  With Settings › General › "Use preview tab" on (`AppSettings.editorUsesPreviewTab`, default off, read at each
  open) a single click opens the preview tab (italic title): a clean preview is replaced in place by the next file
  opened that way; otherwise a new preview tab is inserted after the active tab. At most one preview exists. The preview becomes permanent on its first edit (and stays so after undo), on a double click on its tab or
  on the tree / Changes row, or with Keep Open. Binaries, too-large and missing files open in tabs with their notice;
  a folder shows its Get Info with no active tab (the tabs stay); a cleared selection keeps the active tab. There is
  no limit on open tabs; a closed tab releases its buffer.
- **Rationale:** User scope change 2026-10-30 (DECISIONS "Scope added by the user: editor tabs"); VS Code model,
  made opt-in by DECISIONS "2026-10-30 — User decision: no preview tab by default" (Xcode / JetBrains default).
- **Acceptance:** As stated, each by test.
- **Source:** `App/ViewModels/Editor/EditorTabsViewModel.swift`, `EditorTabsViewModel+Navigation.swift`
  (`openFromSelection`, `singleClickOpenMode`), `EditorTab.swift`, `WorkspaceViewModel.swift` (`select`),
  `WorkspaceViewModel+EditorTabActions.swift` (double click), `GeneralSettingsViewModel.swift`; ADR 0026.
- **Verification hint:** `EditorTabsOpenTests.swift::singleOpenCreatesAPreviewTab`,
  `::secondSingleOpenReplacesThePreviewAtTheSameIndexAndReleasesItsBuffer`, `::newPreviewIsInsertedAfterTheActiveTab`,
  `::openingThePreviewsFilePermanentlyPinsIt`, `::editingPinsThePreviewAndItStaysPinnedAfterUndo`,
  `::onlyOnePreviewExistsAfterManyOpens`, `::keepOpenPinsThePreview`, `::folderOpensNoTabAndShowsItsGetInfoWithNoActiveTab`,
  `::binaryTooLargeAndMissingFilesOpenInTabsWithTheirNotice`, `::clearedSelectionKeepsTheActiveTab`,
  `::closingATabReleasesItsBuffer`; `EditorTabsWorkspaceTests.swift::cleanPreviewIsReplacedWithoutAsking`;
  `EditorTabsWorkspaceActionsTests.swift::doubleClickPinsThePreviewOpenedByItsFirstClick`,
  `::doubleClickOnAChangesRowOpensItsFilePermanently`, `::doubleClickedFileStaysOpenWhenAnotherFileIsSelected`,
  `::openingAnUnopenedFileAtALineSelectsTheRangeInANewTab` (preview tests run with the setting on; the ones that hold
  either way run with both values); default: `EditorTabsDefaultOpenTests.swift::previewTabIsOffByDefault`,
  `::threeSingleClicksOpenThreePermanentTabs`, `::clickingAnOpenFileFocusesItsTab`,
  `::openingAtAPositionOpensAPermanentTab`, `::aClickOnARestoredPreviewPinsIt`, `::togglingTheSettingChangesTheNextOpen`;
  `GeneralSettingsViewModelTests.swift::previewTabToggleReadsAndWritesItsKey`, `::refreshShowsAChangedPreviewTabValue`,
  `::toggleChangesTheNextOpenOfAnOpenWindow`; strip in the top row: `EditorTopRowTests.swift` (all). Double click on
  the real rows: not live-checked.

### FR-EDIT-14 · An open file is focused, not opened again
- **Statement:** Opening a file that already has a tab shall activate that tab without loading the file again and
  without changing its preview / permanent state; activation runs the tab's disk check (reload only when the
  fingerprint changed). Activating a tab (strip click, shortcut, restore) moves the tree / Changes selection to its
  file without reopening it.
- **Rationale:** No duplicate tabs, no needless disk reads.
- **Acceptance:** As stated.
- **Source:** `EditorTabsViewModel.open(_:mode:)`, `activate(_:)`.
- **Verification hint:** `EditorTabsOpenTests.swift::openingAnOpenFileActivatesItWithoutLoadingOrChangingItsPin`,
  `::switchingBackReloadsOnlyWhenTheFingerprintChanged`; `EditorTabsWorkspaceTests.swift::activatingATabMovesTheSelectionWithoutReopening`.

### FR-EDIT-15 · Per-tab state
- **Statement:** Each tab shall keep its own undo stack, dirty state, changed-on-disk banner, deleted / read-only /
  too-large notices, selection, scroll position and soft wrap choice (FR-EDIT-31) across tab switches. EditorKit
  stores the view state (`EditorViewState`) in the buffer when the editor leaves it and restores it, clamped to the
  text, when it returns.
- **Rationale:** Switching tabs must not lose work or position.
- **Acceptance:** As stated.
- **Source:** `EditorViewModel` (one per tab); `Packages/EditorKit/Sources/EditorKit/EditorViewState.swift`,
  `EditorController.swift`.
- **Verification hint:** `EditorTabsOpenTests.swift::dirtyBannerAndReadOnlySurviveSwitching`;
  `EditorViewStateTests.swift::leavingABufferForAnotherAndBackRestoresSelectionAndScroll`,
  `::detachThenANewEditorRestoresTheState`, `::restoredSelectionIsClampedAfterTheTextShrank`. The round trip through
  SwiftUI's `.id(tab.id)` in a real window: not live-checked.

### FR-EDIT-16 · Closing tabs
- **Statement:** Closing a clean tab closes it; a dirty one asks first (FR-EDIT-07). After the active tab closes, the
  tab to its right becomes active, else the one to its left, else none (the selection's Get Info or the project
  summary). Close Others / Close Tabs to the Right close the clean tabs, then ask ONE question about the dirty ones;
  Cancel keeps every dirty tab (the clean ones are already closed). A tab closes with its × button, a middle click,
  the tab menu, or ⌘W while the editor has focus (FR-KEY-04).
- **Rationale:** Safari / VS Code behaviour.
- **Acceptance:** As stated.
- **Source:** `EditorTabsViewModel+Closing.swift`; `App/Views/Editor/Tabs/MiddleClickCatcherView.swift`; `CloseCommandRouter`.
- **Verification hint:** `EditorTabsCloseTests.swift::cleanTabClosesWithoutAsking`,
  `::closingTheActiveTabActivatesTheRightThenTheLeftThenNone`, `::closingAnInactiveTabKeepsTheActiveOne`,
  `::closingTheLastTabShowsTheSelectionsGetInfo`, `::closeOthersClosesCleanTabsAndAsksOnceForTheDirtyOnes`,
  `::closeTabsToTheRightLeavesTheLeftOnes`, `::closeGroupWithAFailedSaveKeepsTheUnsavedTabs`;
  `MiddleClickCatcherViewTests.swift` (all); `EditorTabsFocusTests.swift::closingTheActiveTabWithCommandWFocusesTheNextOne`.
  The × button and a middle click in a real window: not live-checked.

### FR-EDIT-17 · Window close and quit with several dirty tabs
- **Statement:** Closing a project window or quitting while several tabs are dirty shall ask ONE question per window
  listing the files (Save All / Don't Save / Cancel). Save All saves in strip order and stops at the first failure
  (window stays open / quit cancelled, banner). The window's edited dot is on while any tab is dirty; the window
  title is "<active file> — <project>", or the project name without an active tab.
- **Rationale:** One decision per window, as in Xcode.
- **Acceptance:** As stated.
- **Source:** `EditorTabsViewModel.confirmClosingAll(_:)`, `WorkspaceViewModel+EditorTabs.swift`, `TerminationGuard`,
  `ProjectWindowView` (`isDocumentEdited`), `UnsavedChangesPrompt` (`editor.dialog.titleMultiple`, `saveAll`).
- **Verification hint:** `UnsavedChangesCloseTests.swift::windowWithTwoDirtyTabsAsksOnceAndSaveAllClosesIt`,
  `::quitWithTwoDirtyTabsAsksOnce`; `EditorTabsCloseTests.swift::closingAllAsksOnceListingEveryDirtyFile`,
  `::closingAllSaveAllSavesEachAndAFailureStops`, `::closingAllWithoutDirtyTabsDoesNotAsk`;
  `EditorLocalizationTests.swift::dialogForSeveralFilesListsThemAndSavesAll`;
  `EditorTabsWorkspaceTests.swift::windowTitleNamesTheActiveTab`. The real sheet with several files: not live-checked.

### FR-EDIT-18 · Tab strip and tab menu
- **Statement:** The tab strip shall show above the editor whenever tabs exist (also over a folder's Get Info), styled
  like the terminal strip in every theme, scrolling horizontally when the tabs overflow with the active tab scrolled
  into view. A tab shows the file name (italic for the preview), the project-relative path as its tooltip (only
  while it says more than the name or the name is truncated, UX1-15), a × on hover / when active, and a dirty dot in
  place of the × (hover shows ×). While the pointer is over the tabs they keep their widths (UX1-08, the Chrome rule
  of FR-TERM-04): after a close the next tab takes the closed tab's slot, and its hover is re-evaluated from the
  pointer's location, so a second click without moving closes it. Its context menu: Close, Close Others, Close
  Tabs to the Right, Keep Open (preview only), Reveal in File Tree, Reveal in Finder, Copy Path, Copy Relative Path
  (the last and Reveal in File Tree disabled outside the project). Accessibility labels say "preview" / "edited".
  In a window that is not key only a tab's marks (file glyph, diff tag, dirty dot / ×) dim; its title keeps the
  theme's text contrast, the selected title stepping down from `Label` to `SecondaryLabel` (the terminal pills' rule,
  FR-TERM-08).
- **Rationale:** User scope change 2026-10-30; brief 43 Peer 5 item 7 (the whole tab faded to 0.4 / 0.6 in a window
  that is not key, as the pills did before step 43 A2).
- **Acceptance:** Menu items per position and preview; layout math; strings EN + VI; renders in three themes. A tab
  title reaches 4.5:1 (High Contrast 7:1) on the band, the hover plate and the selected chip in every theme, light
  and dark, key and not key.
- **Source:** `App/Views/Editor/Tabs/EditorTabBarView.swift`, `EditorTabButton.swift`, `EditorTabContextMenuContent.swift`;
  `App/Models/Editor/Tabs/EditorTabContextMenu.swift`, `EditorTabLabel.swift`, `TerminalPillTitleLook.swift` (shared title
  rule); `TerminalTabStripLayout` (shared, no "+").
- **Verification hint:** `EditorTabContextMenuTests.swift` (all); `EditorTabStripLayoutTests.swift` (all);
  `EditorTabTitleContrastTests.swift` (all);
  `EditorTabsWorkspaceActionsTests.swift::tabMenuActionsUseTheFileAdapters`, `::tabMenuClosesAndKeepsOpen`,
  `::disabledActionDoesNothing`, `::revealInFileTreeShowsTheFilesTabAndSelectsTheFile`;
  `EditorLocalizationTests.swift::tabAccessibilityLabelsReadInBothLanguages`, `::tabTooltipIsTheProjectRelativePath`;
  opt-in renders `et-kitesky-light/dark`, `et-dusk-dark` (report 18); frozen widths, hover recheck and the tooltip
  rule (UX1-08, UX1-15): `TabStripWidthFreezeTests.swift` (all), `HoverRecheckViewTests.swift` (all),
  `HoverTooltipTests.swift` (all). Hover, tooltips, the open menu and VoiceOver in a real window: not live-checked.

### FR-EDIT-19 · Tabs follow renames and trashes
- **Statement:** A rename in the tree (of the file or a folder above it) shall re-point every affected tab, keeping
  its buffer, undo and unsaved changes, without asking; the change is persisted. A Move to Trash of an item that is
  or contains dirty tabs asks first (FR-EDIT-07); afterwards every tab at or under the item keeps its text and shows
  "deleted on disk" (Save disabled) instead of closing. File system events and app activation reach every tab; a tab
  not loaded yet does nothing.
- **Rationale:** Step 17 F2 ("rename / trash of an open dirty file must not strand edits") adapted to tabs.
- **Acceptance:** As stated.
- **Source:** `EditorTabsViewModel+FileEvents.swift`, `EditorTab.moved(from:to:)`, `EditorViewModel+FileMoves.swift`,
  `MovedURL`, `FileTreeActionsViewModel` (`onItemRenamed`, `confirmTrashingItem`, `onItemTrashed`).
- **Verification hint:** `FileTreeActionsOpenDocumentTests.swift` (all); `EditorTabsRestoreTests.swift::renamedFileIsFollowedKeepingTheDirtyBuffer`,
  `::renamedFolderRepointsTabsInsideIt`, `::onlyRenamesAtOrAboveTheTabMoveIt`,
  `::tabUnderATrashedFolderShowsTheDeletedNoticeAndKeepsItsText`, `::trashingAFolderAsksOnceAboutEveryDirtyTabInsideIt`;
  `EditorTabsWorkspaceTests.swift::renamingTheFolderInTheTreeRepointsTheDirtyTabInsideIt`,
  `::trashingTheFolderMarksTheTabInsideItDeletedAndKeepsItsText`; `MovedURLTests.swift` (all).

### FR-EDIT-20 · Restore tabs per project
- **Statement:** The open tabs (order, preview flag, active tab) shall be stored per project in the typed setting
  `editor.openTabs` on every change and restored when the project's window starts. Missing files are dropped silently
  (a `.debug` log without the path); at most `Limits.maxRestoredEditorTabs` (20) tabs are restored; only the active
  tab is loaded, the others on first activation. At most `Limits.maxRememberedEditorTabProjects` projects are
  remembered (oldest dropped). Tabs opened before the restore finishes win.
- **Rationale:** Pick up where the user left off without hurting launch time (NFR-PERF launch budget).
- **Acceptance:** As stated.
- **Source:** `EditorTabsViewModel+Restore.swift`, `EditorTabsRecord`, `EditorTabRecord`, `AppSettings.editorOpenTabs`,
  `Limits`.
- **Verification hint:** `EditorTabsRestoreTests.swift::everyChangeIsWritten`,
  `::restoreKeepsOrderPreviewAndActiveAndLoadsOnlyTheActiveTab`, `::restoreDropsMissingFilesAndRewritesTheEntry`,
  `::restoreCapsTheNumberOfTabs`, `::restoreKeepsOnlyOnePreview`, `::projectsAreIsolated`,
  `::rememberedProjectsAreCappedOldestFirst`, `::restoreRunsOnceAndYieldsToTabsOpenedMeanwhile`. A real relaunch: not
  live-checked.

### FR-EDIT-21 · Open a file at a position
- **Statement:** `WorkspaceViewModel.open(url:line:column:length:)` (1-based line and column; column and length count
  characters) shall open the file like a single click (a permanent tab, or the preview tab while "Use preview tab" is
  on; or activate its tab, loading a restored one first), select the
  range clamped to the file and the line, and scroll it into view.
- **Rationale:** Entry point for project search (step 19).
- **Acceptance:** As stated, including out-of-range values, the last line and non-ASCII text.
- **Source:** `WorkspaceViewModel+EditorTabActions.swift`, `EditorTabsViewModel+Navigation.swift`;
  `Packages/EditorKit/Sources/EditorKit/TextPosition.swift`, `EditorBuffer+Requests.swift`.
- **Verification hint:** `EditorTabsWorkspaceActionsTests.swift::openingAnUnopenedFileAtALineSelectsTheRangeInANewTab`,
  `::openingAnOpenFileAtALineActivatesItsTabWithoutReloading`, `::openingARestoredTabNotLoadedYetLoadsItThenSelects`,
  `::positionsAreClampedToTheFile`; `TextPositionTests.swift` (all); `EditorRequestsTests.swift` (all).

### FR-EDIT-22 · Replace…
- **Statement:** Edit > Replace… (JetBrains ⌘R, Kite classic ⌥⌘F) shall show the focused editor's find bar in replace
  mode (`NSTextFinder.Action.showReplaceInterface`, through `TextFinderCommand`). The item is enabled only while the
  active tab's editor has keyboard focus and its document is writable (disabled for read-only files).
- **Rationale:** Step 25 round A2 (IntelliJ's Replace; KEY table).
- **Acceptance:** As stated; the real menu item carries the preset's key and a real key event of it runs the item.
- **Source:** `App/Commands/EditorCommands.swift` (`replaceItem`), `EditorLineCommandRouter.swift`, `TextFinderCommand.swift`.
- **Verification hint:** `EditorActionsWorkspaceTests.swift::editorItemsNeedAFocusedEditorAndAWritableDocument`;
  `EditorLineMenuTests.swift::editorItemsAreInTheEditMenuInOrder`, `::withoutAProjectWindowEveryItemIsDisabled`;
  `KeymapMenuLiveTests+EditorActions.swift::newEditItemsMatchTheirRealKeyEvents`. The find bar's replace field
  itself is the system's (not tested by Kite).

### FR-EDIT-23 · Go to Line…
- **Statement:** Edit > Go to Line… (⌘L) shall show a small card (the Quick Open card's look) whose field accepts `N`
  or `N:C` (1-based, positive). Return moves the active editor's caret there, scrolls the line into view and gives the
  editor keyboard focus; a line past the end goes to the last line and a column past the line's end to its end. Other
  text keeps the card open with a hint; Esc or a click outside closes it and returns focus to the editor. The card
  shows the file's line range; while the typed line is past the end it says so and that Return goes to the last line
  (both hints in `SunText`, UX2-55). Enabled only while the editor has keyboard focus.
- **Rationale:** Step 25 round A2.
- **Acceptance:** As stated. EditorKit API: `EditorBuffer.goTo(line:column:)`.
- **Source:** `App/Models/Editor/LineColumnQuery.swift`, `App/ViewModels/Editor/GoToLineViewModel.swift`,
  `WorkspaceViewModel+EditorActions.swift`, `App/Views/Editor/GoToLineOverlay.swift`, `QuickOpenCard.swift`,
  `App/Commands/EditorLineCommands.swift`; `Packages/EditorKit/Sources/EditorKit/EditorBuffer+Requests.swift`.
- **Verification hint:** `GoToLineTests.swift` (all); `EditorActionsWorkspaceTests.swift::goToLineMovesTheActiveEditorsCaret`,
  `::goToLinePastTheEndGoesToTheLastLine`, `::goToLineNeedsAnOpenDocument`; `EditorLineActionTests.swift::goToLineMovesTheCaretScrollsAndFocuses`,
  `::goToLineClampsToTheLastLineAndTheLineEnd`; `GoToLineHintTests.swift` (all, UX2-55).

### FR-EDIT-24 · Toggle Line Comment
- **Statement:** Edit > Toggle Line Comment (⌘/) shall comment the lines the selection touches with the language's
  line comment (`SyntaxLanguage.lineCommentPrefix`: `//` Swift / JavaScript / TypeScript, `#` Python / shell / YAML),
  inserting the marker and a space at the smallest indentation of the non-blank lines (blank lines unchanged); when
  every non-blank line is already commented it removes the marker (and one following space) instead. JSON, Markdown
  and plain text have no line comment: the item is disabled. One undo step.
- **Rationale:** Step 25 round A2.
- **Acceptance:** As stated; a selection ending at the start of a line does not touch that line; CRLF files keep CRLF.
- **Source:** `Packages/EditorKit/Sources/EditorKit/LineEditing+Comment.swift`, `SyntaxLanguage+LineComment.swift`,
  `LineBlock.swift`, `EditorTextView+LineEdit.swift`; `App/Commands/EditorLineCommands.swift`.
- **Verification hint:** `LineEditingTests.swift::commentInsertsTheMarkerAtTheSmallestIndentation`,
  `::uncommentWhenEveryNonBlankLineIsCommented`, `::aMixOfCommentedAndPlainLinesIsCommented`,
  `::commentKeepsTheCaretOnItsText`, `::commentHandlesCRLFAndUnicode`, `::commentOfBlankLinesOrEmptyTextDoesNothing`,
  `::lineCommentPrefixes`; `EditorLineActionTests.swift::eachLineActionIsOneUndoStep`, `::lineActionsReachTheHighlighter`;
  `EditorActionsWorkspaceTests.swift::toggleCommentNeedsALineComment`.

### FR-EDIT-25 · Duplicate Line or Selection
- **Statement:** Edit > Duplicate Line or Selection (⌘D) shall insert a selection again right after itself and select
  the copy; without a selection it shall insert the caret's line below it (the last line gets a line break first) and
  move the caret into the copy. One undo step.
- **Rationale:** Step 25 round A2.
- **Acceptance:** As stated, including empty text, the last line without a break, CRLF and non-ASCII text.
- **Source:** `Packages/EditorKit/Sources/EditorKit/LineEditing.swift`; `App/Commands/EditorLineCommands.swift`.
- **Verification hint:** `LineEditingTests.swift::duplicateCopiesTheCaretLineBelowAndMovesTheCaretIntoTheCopy`,
  `::duplicateOfTheLastLineWithoutBreakAddsOne`, `::duplicateOfEmptyTextAddsAnEmptyLine`,
  `::duplicateOfASelectionInsertsItAfterItselfAndSelectsTheCopy`; `EditorLineActionTests.swift::eachLineActionIsOneUndoStep`.

### FR-EDIT-26 · Delete Line
- **Statement:** Edit > Delete Line shall delete the lines the selection touches with their line break (the last line
  takes the break before it) and put the caret at the start of the line that takes their place. Its key (JetBrains
  ⌘⌫; unbound in Kite classic) is an editor key command (`EditorLineKeyCommands`), not a menu key equivalent: ⌘⌫ is
  also File > Move to Trash, which acts only with tree focus. With editor focus ⌘⌫ deletes the line and never trashes;
  with tree focus Move to Trash is the only item with ⌘⌫; the terminal declines it. In Kite classic ⌘⌫ in the editor
  keeps the system's delete-to-line-start. One undo step.
- **Rationale:** Step 25 round A2; KEY table (contexts E and T disjoint).
- **Acceptance:** As stated.
- **Source:** `Packages/EditorKit/Sources/EditorKit/LineEditing.swift`, `EditorKeyCommand.swift` (⌫ matches the typed
  delete character); `App/Commands/EditorLineKeyCommands.swift`, `EditorLineCommands.swift`, `App/Views/Window/Workspace/WorkspaceMainView.swift`.
- **Verification hint:** `LineEditingTests.swift::deleteRemovesTheTouchedLinesWithTheirBreak`,
  `::deleteOfTheLastLineTakesTheBreakBeforeIt`, `::deleteInEmptyTextDoesNothing`;
  `EditorRequestsTests.swift::commandDeleteCommandMatchesTheTypedDeleteCharacter`; `DeleteLineKeyRoutingTests.swift` (all);
  `EditorLineMenuTests.swift::deleteLineHasNoMenuKeyEquivalent`; `TerminalMenuKeyEquivalentTests.swift` (⌘⌫).

### FR-EDIT-27 · Move Line Up / Down
- **Statement:** Edit > Move Line Up / Move Line Down (JetBrains ⌥⇧↑ / ⌥⇧↓, Kite classic ⌥⌘[ / ⌥⌘]) shall swap the
  lines the selection touches with the line above / below; the selection moves with them. Nothing happens on the first
  / last line (the empty line after a final line break is the text's end, not a line to move). One undo step.
- **Rationale:** Step 25 round A2.
- **Acceptance:** As stated, including the last line without a break, CRLF, multi-line selections and non-ASCII text.
- **Source:** `Packages/EditorKit/Sources/EditorKit/LineEditing.swift`; `App/Commands/EditorLineCommands.swift`.
- **Verification hint:** `LineEditingTests.swift::moveUpSwapsWithTheLineAboveAndTheSelectionFollows`,
  `::moveUpOfTheLastLineWithoutBreak`, `::moveDownSwapsWithTheLineBelowAndTheSelectionFollows`, `::moveIsANoOpAtTheEdges`;
  `EditorLineActionTests.swift::eachLineActionIsOneUndoStep`, `::actionsThatCannotActChangeNothing`,
  `::aReadOnlyEditorIsNotEdited`; `KeymapMenuLiveTests+EditorActions.swift::newEditItemsMatchTheirRealKeyEvents`.

### FR-EDIT-28 · Recent Files
- **Statement:** File > Recent Files… (JetBrains ⌘E; unbound in Kite classic, where ⌘E is Use Selection for Find)
  shall show the Quick Open card listing the project window's open tabs by activation (most recent first, tracked in
  `EditorTabsViewModel` in memory), with the active tab second so the first row is the previous tab and ⌘E ↩
  switches back. Typing filters the tabs with Quick Open's fuzzy matcher (highlights as in Quick Open). Return opens
  the row's tab and focuses its editor. With no open tab the card says so. The item is enabled in any project window
  (also with terminal focus, where the terminal declines ⌘E).
- **Rationale:** Step 25 round A2 (IntelliJ's Recent Files).
- **Acceptance:** As stated.
- **Source:** `App/Models/Editor/Tabs/RecentTabOrder.swift`, `RecentFilesFilter.swift`, `QuickOpenMode.swift`,
  `App/ViewModels/Editor/EditorTabsViewModel+Recent.swift`, `QuickOpenViewModel.swift`, `WorkspaceViewModel+EditorActions.swift`,
  `App/Views/Search/QuickOpenOverlay.swift`, `App/Commands/SearchCommands.swift`.
- **Verification hint:** `RecentTabOrderTests.swift` (all); `RecentFilesFilterTests.swift` (all);
  `EditorActionsWorkspaceTests.swift::recentFilesOpensThePreviousTab`, `::recentFilesAndGoToLineReplaceEachOther`;
  `EditorLineMenuTests.swift::recentFilesFollowsOpenQuicklyInTheFileMenu`;
  `KeymapMenuLiveTests+EditorActions.swift::commandEWithTerminalFocusRunsItsMenuItemInEachPreset`.

### FR-EDIT-29 · Bracket matching
- **Statement:** When the caret (an empty selection, one caret) is right before or right after `(`, `)`, `[`, `]`,
  `{` or `}`, the editor shall box that bracket and its pair (a faint fill in the palette's selection colour with a
  thin outline in its line-number colour, behind the text; light and dark from the app theme). The bracket before the
  caret wins. Brackets inside strings and comments (as the tokenizer sees them) are neither matched nor counted.
  The pair is searched at most `EditorLimits.bracketScanLength` (20 000) UTF-16 units away; farther, or unbalanced,
  nothing is boxed. While highlighting is off (files over the editable size) every bracket counts.
- **Rationale:** Step 44 item 1.
- **Acceptance:** As stated; each kind, nesting, unbalanced, skipped in strings / comments, the limit.
- **Source:** `Packages/EditorKit/Sources/EditorKit/BracketMatcher.swift`, `CodeRangeLookup.swift`,
  `EditorTextView+Brackets.swift`, `EditorController+EditingAids.swift`, `SyntaxHighlighter.swift` (`tokens(ofLine:)`).
- **Verification hint:** `BracketMatcherTests.swift` (all); `EditingAidsViewTests.swift::theCaretNextToABracketBoxesThePair`,
  `::bracketsInStringsAndCommentsAreSkipped`, `::typingAClosingBracketBoxesItsOpener`; render `e44a-brackets-*`.

### FR-EDIT-30 · Auto-close brackets and quotes
- **Statement:** With `editor.autoClosesBrackets` on (default), typing `(`, `[` or `{` shall insert its closer after
  the caret, and typing a quote of the language (`"` everywhere; `'` also in JavaScript, TypeScript, Python, YAML and
  shell; `` ` `` in JavaScript, TypeScript, shell and Markdown; never `'` in plain text or Markdown) its pair, when
  the next character is the line end, whitespace or one of `;:.,=}])>`; a quote also needs no word character or the
  same quote right before it. Typing the closer right before a closer auto-close inserted types over it; Backspace
  between an empty auto-inserted pair deletes both; typing an opener with a selection wraps the selection and keeps
  it selected. Nothing happens inside a string or a comment (the caret's line tokenized with a probe letter at the
  caret), nor in a read-only editor, nor while the user composes text (marked text). Each insertion is one undo step.
  The remembered closers follow edits and are forgotten once the caret leaves them (behind it or another line).
- **Rationale:** Step 44 item 1.
- **Acceptance:** As stated.
- **Source:** `Packages/EditorKit/Sources/EditorKit/AutoCloser.swift`, `AutoClosePairs.swift`,
  `EditorTextView+AutoClose.swift`, `EditorTextView.swift`; `App/Settings/AppSettings.swift`
  (`editorAutoClosesBrackets`), `App/ViewModels/Editor/EditorViewModel.swift`.
- **Verification hint:** `AutoCloseTests.swift` (all); `EditorSettingsViewModelTests.swift::keysAndDefaults`.

### FR-EDIT-31 · Soft wrap per tab
- **Statement:** View > Soft Wrap (a checkmark item, no default shortcut) shall turn soft wrap of the key window's
  active tab on or off; it is disabled without a text document (a diff tab, a notice, no tab). A tab not toggled
  follows Settings > Editor > Soft wrap by default (`editor.wrapsLines`, FR-EDIT-04) live; a toggled tab keeps its
  choice. The choice is remembered with the tabs (`EditorTabRecord.wrapsLines`, optional: older records decode, an
  untoggled tab is written as before, FR-EDIT-20) and restored. Toggling keeps the top line and scrolls the caret's
  line into view.
- **Rationale:** Step 44 item 2.
- **Acceptance:** As stated.
- **Source:** `App/Commands/EditorViewCommands.swift`, `App/ViewModels/Editor/EditorTabsViewModel+SoftWrap.swift`,
  `EditorViewModel+EditorOptions.swift`, `EditorTabsViewModel+Restore.swift`, `App/Models/Editor/Tabs/EditorTabRecord.swift`;
  `Packages/EditorKit/Sources/EditorKit/EditorController.swift` (`revealCaretLine`).
- **Verification hint:** `EditorSoftWrapTabTests.swift` (all); `EditingAidsViewTests.swift::turningSoftWrapOnKeepsTheCaretLineInView`;
  `EditorViewMenuTests.swift::bothItemsAreInTheViewMenuWithoutAKey`; render `e44a-softwrap-min`.

### FR-EDIT-32 · Show Whitespace
- **Statement:** View > Show Whitespace (a checkmark item, no default shortcut) and Settings > Editor > Show whitespace
  shall turn the app-wide setting `editor.showsWhitespace` (default off) on or off; while on, every editor draws a
  faint middle dot on each space and an arrow at each tab (the palette's line-number colour at
  `EditorLayout.whitespaceMarkOpacity`). Only drawing: the text, the undo stack, the change count and the dirty state
  do not change. At most `EditorLimits.whitespaceMarkScanLength` units are checked per draw pass.
- **Rationale:** Step 44 item 3.
- **Acceptance:** As stated.
- **Source:** `Packages/EditorKit/Sources/EditorKit/EditorTextView+Whitespace.swift`, `WhitespaceMark.swift`;
  `App/ViewModels/Settings/EditorSettingsViewModel.swift`, `App/Commands/EditorViewCommands.swift`.
- **Verification hint:** `EditingAidsViewTests.swift::whitespaceMarksAreFoundOnlyWhenShown`,
  `::showingWhitespaceDrawsMarksWithoutChangingTheText`; `EditorViewMenuTests.swift::showWhitespaceIsCheckedWhileOn`;
  render `e44a-whitespace-*`.

### FR-EDIT-33 · Clean-up on save
- **Statement:** With `editor.trimsTrailingWhitespaceOnSave` (default off) a save shall first remove the spaces and
  tabs at the end of every line; with `editor.ensuresFinalNewlineOnSave` (default off) it shall end a non-empty text
  without a final line break with one: `\n` in the buffer of an LF, CRLF or CR file (written in the file's own ending,
  FR-EDIT-05), the first line ending of a mixed file. A Markdown document (language detected as Markdown) is never
  trimmed, since two trailing spaces are a hard line break there; its final line break still applies (the switch's
  hint says so). The clean-up applies on File > Save, Save All and Save in the
  unsaved-changes questions (all through `EditorViewModel.save()`), as ONE undoable edit of the buffer (the editor
  shows what was written; Undo brings the whitespace back), the caret kept on its line. Never for a read-only
  document; files the editor does not show (binary, too large to load) are never saved. Encoding and BOM are kept.
- **Rationale:** Step 44 item 6.
- **Acceptance:** Off: the written text is exactly the buffer; on: as stated.
- **Source:** `Packages/EditorKit/Sources/EditorKit/SaveCleanup.swift`, `SaveCleanupOptions.swift`,
  `EditorBuffer+SaveCleanup.swift`; `App/ViewModels/Editor/EditorViewModel+EditorOptions.swift`, `EditorViewModel.swift`.
- **Verification hint:** `SaveCleanupTests.swift` (all); `SaveCleanupBufferTests.swift` (all);
  `SaveCleanupSaveTests.swift` (all, `::aMarkdownDocumentKeepsItsTrailingWhitespaceButGetsTheFinalBreak`).

### FR-EDIT-34 · Settings > Editor
- **Statement:** The Settings window shall have an Editor tab (EN "Editor", VI "Soạn thảo") after General with
  the groups Editing (VI "Chỉnh sửa"; Soft wrap by default, Show whitespace, Auto-close brackets and quotes), Tabs (Use preview tab,
  moved from General) and On save (Trim trailing whitespace, Ensure final newline, with a footnote). Every switch is a
  `SettingsSwitchRow` with its `SettingsControl` id (Search Everywhere's Settings rows find and focus them, EN and VI
  keywords); the whole pane shows without scrolling at Medium and Extra Large, in English and Vietnamese. The editor
  options live in `EditorSettingsViewModel`, owned by the shared `AppearanceSettingsViewModel` (`editor`).
- **Rationale:** Step 44 item 5 of brief 44's Peer 1.
- **Acceptance:** As stated.
- **Source:** `App/Views/Settings/EditorSettingsView.swift`, `SettingsView.swift`, `GeneralSettingsView.swift`;
  `App/Models/Settings/SettingsTab.swift`, `SettingsControl.swift`; `App/ViewModels/Settings/EditorSettingsViewModel.swift`.
- **Verification hint:** `EditorSettingsViewModelTests.swift` (all); `SettingsAppearanceFitTests.swift::wholeEditorPaneIsVisibleWithoutScrolling`;
  `ExtraLargeTextLayoutTests+Settings.swift::switchRowsFitTheSettingsWindow`; `SettingsLocalizationTests.swift`;
  renders `e44a-settings-editor-*`, `fgD-settings-editor-*`.

### FR-EDIT-35 · Markdown preview
- **Statement:** View > Markdown Preview (checkmark; ⇧⌘V in both presets, `ShortcutAction.markdownPreview`) shall be
  enabled only while the active tab shows a Markdown document and shall turn that tab's preview on or off. The choice
  is per tab and remembered with the tabs (`EditorTabRecord.showsMarkdownPreview`, written only when on, so older
  records decode with the preview off). Only a tab whose file name is a Markdown name (`.md`, `.markdown`, `.mdx`)
  has a preview: renaming a previewed file to another name stops and drops its preview (no more parsing), and a
  remembered preview flag for another file name is not restored; either way the flag is written as off. With the
  preview on, the main area shows the editor leading and the rendered
  preview trailing, split evenly with a hairline, when each gets at least `Layout.markdownPreviewMinPaneWidth` (280 pt,
  scaled with the UI text size); in a narrower main area (the minimum window) the preview alone. The preview follows
  the buffer live: every text change renders after `Timing.markdownPreviewDebounce` (250 ms; the first render at
  once), the text is parsed off the main actor (EditorKit's pure `MarkdownBlockParser`, then every block's inline
  text, `MarkdownInlineTexts`, so the views only style it), and text over
  `Limits.maxMarkdownPreviewSize` (512 KiB) shows the notice "Larger than 512 KB — not previewed" instead.
  Turning the preview on beside the editor keeps the same editor (keyboard focus, selection, scroll position);
  turning it off gives the editor keyboard focus (also a new editor after a preview shown alone).
- **Rationale:** Step 44 item 7.
- **Acceptance:** As stated; the menu item sits in the View menu under Show Whitespace.
- **Source:** `App/Commands/PreviewCommands.swift`; `App/ViewModels/Editor/MarkdownPreviewViewModel.swift`,
  `EditorTabsViewModel+MarkdownPreview.swift`; `App/Views/Editor/Preview/MarkdownSplitView.swift`, `MarkdownPreviewView.swift`;
  `App/Models/Editor/Preview/MarkdownPreviewLayout.swift`; `App/Shortcuts/ShortcutRegistry+Preview.swift`.
- **Verification hint:** `MarkdownPreviewViewModelTests.swift` (all, `::theRenderCarriesTheParsedInlineTextSoViewsDoNotParse`);
  `MarkdownPreviewToggleTests.swift` (all, `::renamingAPreviewedFileToAnotherLanguageStopsAndDropsThePreview`,
  `::aRestoredPreviewFlagForAFileThatCannotPreviewIsDropped`);
  `MarkdownPreviewLayoutTests.swift` (all); `MarkdownPreviewMenuTests.swift` (all); `MarkdownPreviewFocusTests.swift`
  (all); `KeymapPresetTableTests.swift`; renders `e44b-markdown-wide-*`, `e44b-markdown-min-*`.

### FR-EDIT-36 · Markdown rendering
- **Statement:** The preview shall render, natively and locally (no WebKit, no HTML engine, no network): ATX and
  setext headings (levels 1–2 with a rule under them), paragraphs with hard breaks, emphasis, strong, strikethrough,
  code spans, links, fenced and indented code (in the editor's font and size, scrolling sideways), block quotes,
  bullet, ordered and task lists with nesting, thematic breaks and GitHub pipe tables with column alignment. Raw HTML
  shows as its literal text. Container nesting deeper than `MarkdownLimits.maxNesting` (16) is read as text. An image
  that stands alone in a paragraph is shown only when it is a local file (a relative path, a `/`-rooted path from the
  project folder, or a `file:` URL) inside the project folder, also after resolving symbolic links, within
  `Limits.markdownImages` (10 MiB, 40 megapixels), decoded off the main actor; any other image (`http`, `https`,
  `data:`, `//host`, outside the project, unreadable, too large) shows its alt text, the mark "(image not loaded)" and
  the reason as help text, and is never loaded. An inline image among text shows its alt text with the same mark.
  Colors follow the app theme (FR-EDIT-12), type follows the UI text size; text is selectable. Link reference
  definitions are not resolved (they show as text).
- **Rationale:** Step 44 item 7.
- **Acceptance:** As stated.
- **Source:** `Packages/EditorKit/Sources/EditorKit/MarkdownBlockParser.swift`, `MarkdownBlockReader*.swift`,
  `MarkdownLine.swift`, `MarkdownFence.swift`, `MarkdownListMarker.swift`, `MarkdownTableRow.swift`,
  `MarkdownImageScanner.swift`, `MarkdownHeadingSlugger.swift`; `App/Models/Editor/Preview/MarkdownInlineText.swift`,
  `MarkdownImageResolver.swift`; `App/ViewModels/Editor/MarkdownPreviewViewModel+Images.swift`; `App/Views/Editor/Preview/Markdown*View.swift`.
- **Verification hint:** `MarkdownBlockParserTests.swift` (all); `MarkdownParserPerformanceTests.swift` (all);
  `EditorBufferRevisionTests.swift`; `MarkdownInlineTextTests.swift`; `MarkdownImageResolverTests.swift`;
  `MarkdownPreviewImageTests.swift`; renders `e44b-markdown-*`.

### FR-EDIT-37 · Links in the Markdown preview
- **Statement:** A link shall act only on click. A relative, `/`-rooted or `file:` link to a file inside the project
  opens it in Kite (`WorkspaceViewModel.open(url:line:column:length:)`, line 1) once its real path (symbolic links
  resolved, checked off the main actor like images) is inside the project's real path; a link leaving the project,
  also through a symbolic link, does nothing. `#anchor` scrolls the preview to the heading with that GitHub-style anchor. `http`/`https` (with a host)
  and `mailto` ask first in an alert ("Open example.org in your browser?" / "Write to someone@example.org in your mail
  app?", the full link as the message, Open / Cancel; VI "Mở … trong trình duyệt?", "Mở" / "Hủy") and only Open hands
  the link to the system (`ExternalURLOpening`, CoreKit; `WorkspaceExternalURLOpener` in the app, inert under tests).
  Every other scheme does nothing.
- **Rationale:** Step 44 item 7; CLAUDE.md §6 (no network from the app).
- **Acceptance:** As stated.
- **Source:** `App/Models/Editor/Preview/MarkdownLinkRouter.swift`, `ExternalLinkPrompt.swift`;
  `App/ViewModels/Editor/MarkdownPreviewViewModel+Links.swift`; `Packages/CoreKit/Sources/CoreKit/ExternalURLOpening.swift`;
  `App/Services/Shared/WorkspaceExternalURLOpener.swift`.
- **Verification hint:** `MarkdownLinkRouterTests.swift` (all); `MarkdownPreviewLinkTests.swift` (all,
  `::aSymbolicLinkLeavingTheProjectOpensNothing`);
  `MarkdownPreviewToggleTests.swift::aLinkedFileOpensThroughTheWorkspace`; `PreviewLocalizationTests.swift`.

### FR-EDIT-38 · Image preview
- **Statement:** A file named `.png`, `.jpg`/`.jpeg`, `.gif`, `.heic`, `.tiff`/`.tif`, `.bmp`, `.webp` or `.ico` (any
  case; SVG stays text) shall open in its tab as a read-only image: decoded off the main actor by `ImageFileLoading`
  (CoreKit; `ImageIOImageFileLoader` in FileSystemKit, first frame, EXIF orientation applied) within
  `Limits.previewImages` (50 MiB, 64 megapixels, checked before decoding). A bar above it shows the size info
  ("1,024 × 768 pixels, 48 kB"; VI "điểm ảnh"), the zoom percentage and Zoom Out, Zoom In, Actual Size (shown as
  the ratio "1:1", so it does not read as a third magnifier) and Zoom to Fit (help text and VoiceOver label each; no keyboard shortcuts, ⌘+/⌘−/⌘0 being the code font's in Kite classic).
  The image is fitted to the area by default (never enlarged above 100 %), zoom steps are `Limits.imageZoomSteps`,
  pinching zooms freely within them, and no zoom shows the image's longest side above
  `Limits.imagePreviewMaxShownSide` (8192 pt). Transparency shows over a checkerboard of theme colors (a plain neutral
  fill above `Limits.imagePreviewCheckerboardMaxArea`). While the image is larger than the area, its scrollers stay
  on screen (legacy style whatever the system's scroll bar setting) and a drag pans it with the open / closed hand
  (UX2-57). The tab is never dirty, Save is disabled, the Info button
  shows its Get Info, and it opens, closes, follows renames and is remembered like any tab (FR-EDIT-13..20). A file
  that does not decode, or is over the limits, opens as before (FR-EDIT-02).
- **Rationale:** Step 44 item 8.
- **Acceptance:** As stated.
- **Source:** `App/ViewModels/Editor/EditorViewModel+Image.swift`, `ImagePreviewViewModel.swift`; `App/Models/Editor/Preview/ImageZoom.swift`,
  `ImagePreviewFormat.swift`, `ImagePreviewText.swift`; `App/Views/Editor/Preview/ImagePreviewView.swift`,
  `ImagePreviewToolbar.swift`, `CheckerboardView.swift`, `ImagePanView.swift`, `ImagePanScrollView.swift`,
  `ImagePanDocumentView.swift`; `Packages/FileSystemKit/Sources/FileSystemKit/ImageIOImageFileLoader.swift`.
- **Verification hint:** `EditorImagePreviewTests.swift` (all); `ImageZoomTests.swift` (all);
  `ImagePreviewFormatTests.swift`; `PreviewLocalizationTests.swift::imageSizeInfoInBothLanguages`;
  `ImageIOImageFileLoaderTests.swift` (all); `ImagePanScrollViewTests.swift` (all, UX2-57); renders
  `e44b-image-fit-*`, `e44b-image-zoom-*`.

### FR-EDIT-39 · Multiple carets
- **Statement:** The editor shall hold several carets and selections (`CaretSet`, EditorKit: sorted, never
  overlapping; carets that meet merge, two selections that only touch stay apart; the caret added last is the
  primary). A single click with ⌥ alone adds a caret, or removes the extra caret under it (the only caret is never
  removed); AppKit's ⌥-drag rectangular selection, and any other selection of several ranges (the find bar's Select
  All), becomes the carets once the mouse is up. A click without ⌥, Go to Line or the find bar returns to one
  caret; Escape returns to the primary one (with one caret Escape does what it did before). With several carets:
  typing, Return (keeping each line's indentation), Tab (each caret's next tab stop), ⇧Tab (each touched line
  outdented once), Delete and Forward Delete act at every caret as ONE undo step, later carets moved by the earlier
  edits; Paste gives each caret one line when the clipboard has as many lines as there are carets (one final line
  break ignored), otherwise the whole text at each; Copy joins the selections with line breaks, Cut also deletes them
  (one undo step). ← → ↑ ↓, ⌥← ⌥→ and ⌘← ⌘→ (and ⌃A ⌃E), with or without ⇧, move every caret, merging the ones that
  meet; ↑ ↓ go by visual line. Home and End keep scrolling the document (macOS) and keep the carets. Any other command
  (e.g. ⌥⌫, Select All, input-method composition) first returns to the primary caret and acts on it alone.
  [design choices, step 44 Peer 3] Auto-close and type-over (FR-EDIT-30) are skipped with several carets (a bracket is
  typed as it is). The line actions (FR-EDIT-24..27) return to the primary caret and act on its lines only. The
  bracket highlight (FR-EDIT-29), the current-line band and the gutter's current number follow the primary caret.
  Extra carets are drawn as bars in the palette's insertion point color (no blink), extra selections in its selection
  color, in light and dark themes. A read-only editor accepts and moves carets but refuses every edit. The carets are
  kept when the tab is switched (the buffer's view state; the last one in the text is primary afterwards). One caret is AppKit's own
  selection, so single-caret typing runs exactly as before.
- **Rationale:** Step 44 item 4.
- **Acceptance:** As stated; 50 carets in a 10k-line file type within `MultiCaretPerformanceTests`' budget (median <
  60 ms, max < 120 ms per keystroke, Debug, opt-in `KITE_PERF_TESTS=1`).
- **Source:** `Packages/EditorKit/Sources/EditorKit/Caret.swift`, `CaretSet.swift`, `CaretEditing.swift`,
  `CaretEdit.swift`, `TextReplacement.swift`, `CaretMotion.swift`, `CaretClipboard.swift`,
  `EditorTextView+Carets.swift`, `EditorTextView+CaretCommands.swift`.
- **Verification hint:** `CaretSetTests.swift`, `CaretEditingTests.swift`, `MultiCaretSelectionViewTests.swift`,
  `MultiCaretEditingViewTests.swift`, `MultiCaretMouseTests.swift` (all; the mouse-down seam
  `handleMouseDown(at:modifiers:clickCount:track:)`); `MultiCaretPerformanceTests.swift`; renders `e44c-carets-*`.

### FR-EDIT-40 · Select Next Occurrence
- **Statement:** Edit > Select Next Occurrence (JetBrains ⌃G, Kite classic ⌥⌘E, `ShortcutAction.selectNextOccurrence`;
  enabled while an editor with a document has keyboard focus, read-only files included) shall, when the primary caret
  has no selection, select the word each empty caret is in or next to (letters, digits, `_`, non-ASCII); with a
  selection, add the next occurrence of the primary selection's text (case-sensitive, literal, searching after it and
  wrapping around to the start, skipping text a caret already holds) as a new selection that becomes primary, and
  scroll it into view. Nothing changes when there is no word at the caret or no occurrence left.
- **Rationale:** Step 44 item 4. ⌘D (VS Code's key) is Duplicate Line in both presets, so each preset uses its IDE's
  key (IntelliJ's Add Selection for Next Occurrence ⌃G, Xcode's ⌥⌘E) [design choice].
- **Acceptance:** As stated; both keys free in their presets (`Keymap.conflicts()`); the item is in the Edit menu
  after Move Line Down; EN "Select Next Occurrence", VI "Chọn lần xuất hiện tiếp theo".
- **Source:** `Packages/EditorKit/Sources/EditorKit/OccurrenceSelector.swift`, `EditorController+Carets.swift`,
  `EditorBuffer+Requests.swift` (`selectNextOccurrence()`); `App/Commands/EditorLineCommands.swift`;
  `App/Shortcuts/ShortcutRegistry+Carets.swift`.
- **Verification hint:** `OccurrenceSelectorTests.swift` (all);
  `MultiCaretSelectionViewTests.swift::selectNextOccurrenceSelectsTheWordThenAddsTheNextAndScrollsToIt`;
  `EditorLineMenuTests.swift`; `KeymapMenuLiveTests+EditorActions.swift::newEditItemsMatchTheirRealKeyEvents`;
  `KeymapPresetTableTests.swift`; renders `e44c-occurrences-*`.

### FR-EDIT-41 · Code folding
- **Statement:** The editor shall fold regions of a document: a folded region shows its first line followed by a
  placeholder (a faint rounded box with "⋯", in the theme's line-number color, light and dark) and hides the rest.
  Regions: by indentation in every language (a non-blank line followed by lines indented deeper; blank lines inside
  belong to the region, blank lines after it do not; a tab counts to the next tab stop); by brackets in Swift,
  JavaScript, TypeScript and JSON (`{ }`, `[ ]`, `( )` whose pair spans lines, ignoring brackets in strings and comments
  by the language's tokenizer; the region hides from after the opener to before the closer, so it reads `{⋯}`; the
  outermost pair opened on a line is that line's region; an indentation region that would cross a bracket region is
  dropped); by ATX headings in Markdown (up to the next heading of the same or a higher level, not in fenced code). A
  document longer than `EditorLimits.foldScanMaxLength` (2,000,000 UTF-16 units) or `foldScanMaxLines` (50,000 lines)
  has no regions. Folding changes only the layout (null glyphs through the layout manager's delegate): never the text,
  the undo stack, the change count or what Save writes. The gutter has a marker column right of the line numbers: a
  down chevron on an open region's first line while the pointer is over the gutter, a right chevron on a folded one
  always (tool tips "Fold" / "Unfold"); a click in the column on such a line toggles the fold; folded lines get no
  number and the numbers stay the real line numbers. Clicking the placeholder unfolds and puts the caret at the fold's
  start. View > Fold folds the region whose first line is the caret's line, else the innermost open region holding the
  caret; Unfold unfolds the folds starting on the caret's line; Fold All folds every region (nested ones too); Unfold
  All unfolds every fold (keys in the keymap table; the items are enabled while an editor with a document has keyboard
  focus, read-only files included). A fold that would hide the caret moves the caret to the fold's start first. Folds
  belong to the open tab (its buffer) while it is open, also across a tab switch, a rebuilt editor and the Markdown
  preview toggle; they are not saved and not restored after relaunch [Lead decision]. Soft wrap, Show Whitespace and
  the bracket highlight stay correct with folds (nothing is drawn for folded text).
- **Rationale:** Step 44 item 5.
- **Acceptance:** As stated; markers of open regions only on hover [design choice, step 44 Peer 4: the regions are
  found for the whole document, which the gutter does off the main thread and caches per text revision, so typing
  never waits for it]; in a 10k-line Swift file folding and unfolding one region < 100 ms together, Fold All (regions
  found cold) and Unfold All < 500 ms each, typing with every region folded median < 16 ms per keystroke
  (`FoldingPerformanceTests`, Debug, opt-in `KITE_PERF_TESTS=1`); menu items EN "Fold", "Unfold", "Fold All", "Unfold
  All", VI "Thu gọn", "Mở rộng", "Thu gọn tất cả", "Mở rộng tất cả".
- **Source:** `Packages/EditorKit/Sources/EditorKit/FoldRegion.swift`, `FoldRegionFinder.swift`,
  `IndentationFoldFinder.swift`, `BracketFoldFinder.swift`, `MarkdownFoldFinder.swift`, `FoldSet.swift`,
  `FoldingLayoutDelegate.swift`, `EditorFolding.swift`, `EditorTextView+Folding.swift`,
  `EditorController+Folding.swift`, `LineNumberGutterView+FoldMarkers.swift`, `EditorFoldAction.swift`,
  `EditorBuffer+Folding.swift`; `App/Commands/EditorFoldCommands.swift`, `App/Shortcuts/ShortcutRegistry+Folding.swift`.
- **Verification hint:** `FoldRegionFinderTests.swift`, `FoldSetTests.swift`, `FoldingViewTests.swift` (all);
  `FoldingPerformanceTests.swift`; `EditorFoldMenuTests.swift`;
  `KeymapMenuLiveTests+EditorActions.swift::newEditItemsMatchTheirRealKeyEvents`; `KeymapPresetTableTests.swift`;
  renders `e44d-folded-*`, `e44d-foldall-*`.

### FR-EDIT-42 · Folds never hide the caret, a selection or a find result
- **Statement:** Any caret or selection change (typing, arrows, a click, Go to Line, opening a file at a position
  FR-EDIT-21, undo, every caret of several FR-EDIT-39, Select Next Occurrence FR-EDIT-40) shall first unfold every fold
  an end of a selection or a caret would be hidden in (strictly inside the folded range; a caret right before or right
  after the placeholder is shown, and a selection around a whole fold keeps it folded). The find bar's current match
  (shown through `scrollRangeToVisible` / `showFindIndicator`) unfolds the folds holding it. An edit inside or touching
  a folded range (also at its very start or end) unfolds it before it is made; folds after an edit move with their
  text (also on undo); an edit made on the text storage without the editor drops the folds it touches, which are laid
  out again before the next draw; reloading the file from disk drops every fold.
- **Rationale:** Step 44 item 5 ("folds never hide a find result or the caret").
- **Acceptance:** As stated. While the text changes, ranges the layout manager scrolls into view itself unfold nothing
  (measured: without that, typing above folds opened one at the bottom of the window).
- **Source:** `EditorTextView.swift` (`setSelectedRanges`, `shouldChangeText`, `scrollRangeToVisible`,
  `showFindIndicator`), `EditorTextView+Carets.swift` (`setCarets`), `EditorFolding.swift`, `EditorBuffer.swift`
  (`moveFolds`), `FoldSet.swift`.
- **Verification hint:** `FoldingRevealTests.swift` (all), `FoldSetTests.swift`.

---

## GIT — Git panel

### FR-GIT-01 · Status source
- **Statement:** Kite shall read the repository state with one `git rev-parse --path-format=absolute --show-toplevel
  --git-path MERGE_HEAD --git-path rebase-merge --git-path rebase-apply`, then run `git status --porcelain=v2 -z
  --branch --untracked-files=all` in the repository root. It parses only this machine-readable output.
- **Rationale:** `CLAUDE.md §5` (machine-readable output only). `--untracked-files=all` ignores the user's
  `status.showUntrackedFiles`, so the panel is consistent.
- **Acceptance:** (1) Exactly these subcommands and arguments are run. (2) Opening a subdirectory of a repository
  uses the repository root.
- **Source:** `CLAUDE.md §5`; PROMPT "Scope — IN" 6; DECISIONS 2026-10-29 "Step 4 GitKit service accepted".
- **Verification hint:** `GitCommandInvocationTests.swift::probeAndStatusCalls`;
  `CLIGitServiceStatusTests.swift::statusFromSubdirectoryUsesRepositoryRoot`.

### FR-GIT-02 · HEAD display (branch / detached / unborn)
- **Statement:** Kite shall show the branch name; for a detached HEAD, "Detached at <first 7 hex digits>"; for a
  branch without commits, "<branch> — No commits yet"; when git reports no branch headers, an "unknown" title.
- **Rationale:** `CLAUDE.md §5` (detached HEAD, no commits yet); PROMPT "current branch / detached state".
- **Acceptance:** (1) Each `GitHead` case gives its title. (2) The detached title uses
  `Limits.shortObjectIDLength` (7) hex digits.
- **Source:** `CLAUDE.md §5`; PROMPT "Scope — IN" 6; `App/Models/Git/Changes/GitStatusPresentation.swift`.
- **Verification hint:** `GitStatusPresentationTests.swift::detachedHeadShowsShortObjectID`, `::unbornBranchSaysNoCommitsYet`;
  `GitStatusParserBranchTests.swift::detachedHead`, `::noCommitsYetIsUnborn`;
  `CLIGitServiceStatusTests.swift::detachedHeadReportsCommitOid`, `::noCommitsYetIsUnborn`.

### FR-GIT-03 · Ahead / behind
- **Statement:** Kite shall show the non-zero counts of "↑ahead ↓behind" when the branch has an upstream, and
  nothing when there is no upstream, the upstream is gone, or the branch is in sync with it.
- **Rationale:** PROMPT: "ahead/behind". Step 41b: the line shows only what needs action, and VoiceOver says what is
  seen.
- **Acceptance:** (1) Ahead and behind: "↑1 ↓2", spoken "Branch main, 1 ahead, 2 behind". (2) Ahead only: "↑1",
  spoken "Branch main, 1 ahead". (3) Behind only: "↓2", spoken "Branch main, 2 behind". (4) In sync (both zero): no
  counts and no extra spacing, spoken "Branch main". (5) Without an upstream, or with a gone upstream, no counts are
  shown. Counts are locale-formatted (FR-L10N-02); the tooltip is the spoken text, only while the line gives part
  of itself up (a count, the phrase, the pill or the name's middle, UX1-15). The pointing hand over the button comes
  from a cursor rect, never the cursor stack (UX1-13).
- **Source:** PROMPT "Scope — IN" 6; brief 41b item 3.
- **Verification hint:** `GitStatusPresentationTests.swift::branchWithUpstreamShowsAheadBehind`, `::branchWithoutUpstreamHasNoAheadBehind`;
  `GitStatusParserBranchTests.swift::aheadBehindWithUpstream`, `::upstreamGoneHasNoAheadBehind`, `::branchWithoutUpstream`;
  `AheadBehindVisibilityTests.swift::aheadOnlyShowsTheUpArrow`, `::behindOnlyShowsTheDownArrow`,
  `::bothShowBothArrows`, `::inSyncShowsNoCounts`, `::singleCountsFollowTheLocale`, `::textIsNilWhenInSync`.

### FR-GIT-04 · Merge / rebase in progress
- **Statement:** Kite shall show "Merge in progress" or "Rebase in progress" while a merge or rebase is stopped in
  the repository. Rebase is checked first.
- **Rationale:** `CLAUDE.md §5`: "merge/rebase in progress".
- **Acceptance:** (1) `MERGE_HEAD` gives merging. (2) `rebase-merge` or `rebase-apply` gives rebasing. (3) The two
  notices differ. Cherry-pick and revert are **not** detected (known limitation, DECISIONS 2026-10-29 "Step 4").
- **Source:** `CLAUDE.md §5`; `Packages/GitKit/Sources/GitKit/RepositoryProbe.swift`.
- **Verification hint:** `GitStatusPresentationTests.swift::mergeAndRebaseShowDistinctNotices`;
  `CLIGitServiceStateTests.swift::mergeConflictIsMergingAndConflicted`, `::stoppedRebaseIsRebasing`.

### FR-GIT-05 · Grouped changes
- **Statement:** Kite shall list changed files in four sections, in this order: Conflicted, Staged, Changes
  (unstaged), Untracked. Empty sections are hidden. A file that is both staged and modified appears in both Staged
  and Changes. A rename or copy shows "original → path". Each row has a localized status label (modified, added,
  deleted, renamed, copied, type changed, conflicted, untracked). Ignored entries appear in no section. A row's full
  path is its tooltip only while the row cuts or drops its name or folder (UX1-15). When rows move under a still
  pointer (a stage, an unstage), the hover is re-evaluated from the pointer's location, so the row now under it shows
  its actions and a second click without moving acts on it (UX1-08).
- **Rationale:** PROMPT: "list of staged / unstaged / untracked / conflicted files"; UX1-08, UX1-15.
- **Acceptance:** (1) The section order is as stated, with empty sections omitted. (2) Within a section, rows keep
  git's order. (3) Conflicted entries are only in Conflicted. (4) The status labels are distinct and localized.
- **Source:** PROMPT "Scope — IN" 6; `Packages/CoreKit/Sources/CoreKit/GitStatus+Groups.swift`, `App/Models/Git/Changes/GitStatusPresentation.swift`.
- **Verification hint:** `GitStatusPresentationTests.swift::sectionsAreGroupedAndOrdered`, `::statusLabelsAreLocalizedAndDistinct`;
  `GitStatusGroupsTests.swift::groupsMixedChangesPreservingOrder`; `GitStatusParserChangeTests.swift::conflictsAreOnlyInConflicted`,
  `::ignoredRecordIsInNoGroup`, `::stagedAndUnstagedSameFile`, `::renameHasOriginalPath`. Note:
  `statusLabelsAreLocalizedAndDistinct` does not cover the conflicted label.

### FR-GIT-06 · Clean repository
- **Statement:** Kite shall show a "clean" state (keys `git.clean.title` / `git.clean.message`) when a repository
  has no changes.
- **Rationale:** A clean repository should be clearly different from "not loaded".
- **Acceptance:** A status with no sections shows the clean state.
- **Source:** as built (`App/Views/Git/Changes/GitPanelView.swift`, `GitStatusPresentation.isClean`).
- **Verification hint:** `CLIGitServiceStatusTests.swift::cleanRepositoryWithCommit`;
  `GitStatusParserBranchTests.swift::cleanRepoHasBranchAndNoChanges`; the view: manual.

### FR-GIT-07 · Change count on the Changes tab
- **Statement:** Kite shall title the sidebar tab "Changes (N)" and show N on the Changes chip's badge, where N is
  the number of distinct changed paths (compared by their bytes). A file that is both staged and modified counts
  once, so the chip and the project rail tile always show the same number (one source:
  `GitStatusPresentation.changedFileCount`). With no changes, the title is "Changes" and there is no badge.
- **Rationale:** DECISIONS 2026-10-29 "Step 7b": "Changes shows the count".
- **Acceptance:** (1) The count is shown only when N > 0. (2) Each path is counted once, also for renames (staged and
  modified), conflicts, untracked files and submodules. (3) Chip == rail tile == N.
- **Source:** DECISIONS 2026-10-29 "Step 7b file tree + git panel accepted".
- **Verification hint:** `WorkspaceViewModelTests.swift::changesTabTitleShowsTheCountOnlyWhenThereAreChanges`;
  `GitStatusPresentationTests.swift::sectionsAreGroupedAndOrdered`, `::everyKindOfChangeCountsOncePerFile`;
  `GitChangesViewModelTests.swift::theChipAndTheRailCountFiles`. The
  locale-aware number formatting asked for by DECISIONS (step 8 clean-ups) is **not built**: the code uses
  `String(format:)` with `%lld`.

### FR-GIT-08 · Not a repository
- **Statement:** When the project folder is not inside a git repository, Kite shall show a friendly empty state
  ("Not a git repository"), with no error banner, and disable the `.gitignore` toggle.
- **Rationale:** PROMPT: "Non-repo folder shows a friendly empty state"; `CLAUDE.md §5`.
- **Acceptance:** (1) `GitError.notARepository` gives the state `.notARepository`. (2) The banner stays empty. (3)
  The ignore checker is never called.
- **Source:** PROMPT "Scope — IN" 6; `CLAUDE.md §5`.
- **Verification hint:** `GitPanelViewModelTests.swift::notARepositoryShowsEmptyStateWithoutBanner`;
  `CLIGitServiceStateTests.swift::folderOutsideAnyRepositoryIsNotARepository`;
  `WorkspaceViewModelTests.swift::nonRepositoryDisablesGitignoreAndNeverCallsTheChecker`.

### FR-GIT-09 · Git unavailable
- **Statement:** When the first status read fails for any reason other than "not a repository" (git not found,
  timeout, non-zero exit, parse failure), Kite shall show "Git status unavailable" and put the error in the banner.
  A later failure keeps the last good status on screen and reports the error in the banner.
- **Rationale:** DECISIONS 2026-10-29 "Step 7b": the `unavailable` state; `CLAUDE.md §6`.
- **Acceptance:** (1) A first failure gives `.unavailable` and a banner. (2) A failure after a good status keeps
  `.ready` and sets the banner. (3) A missing `git` never launches a process.
- **Source:** DECISIONS 2026-10-29 "Step 7b file tree + git panel accepted"; `CLAUDE.md §6`.
- **Verification hint:** `GitPanelViewModelTests.swift::firstStatusErrorShowsUnavailable`, `::otherErrorGoesToBannerAndKeepsLastStatus`;
  `GitServiceFailureTests.swift::missingGitNeverRunsAProcess`.

### FR-GIT-10 · Waiting and loading states
- **Statement:** Kite shall show "Reading git status…" with a spinner from the moment the workspace opens: first
  while the shell environment is resolved (git is located on its PATH), then until the first status arrives. The
  view is the same for `.waitingForEnvironment` and `.loading`. The tree does not wait for git.
- **Rationale:** Git must run with the resolved environment (`CLAUDE.md §4`).
- **Acceptance:** (1) The state is `.waitingForEnvironment` until git is attached, then `.loading`, then a result.
  (2) The tree root loads while the environment is still loading. (3) The panel is attached once the environment is
  ready even when another part of the workspace (the Quick Open index, a restored diff tab, an AI tab's session
  baseline) resolved the git services first; it never stays on "Reading git status…" for that reason (GITSTATUSHANG).
- **Source:** `CLAUDE.md §4`; DECISIONS 2026-10-29 "Step 2 ProcessKit accepted" (resolve once, inject);
  `docs/decisions/2026-12/2026-12-10-git-panel-attach-keyed-on-the-panel.md`.
- **Verification hint:** `GitPanelViewModelTests.swift::waitsForTheEnvironmentUntilAttached`, `::attachShowsTheStatus`;
  `WorkspaceViewModelTests.swift::gitShowsLoadingWhileTheEnvironmentLoadsAndTheTreeDoesNotWait`,
  `::gitPanelIsAttachedWhenAnotherCallerResolvedTheServicesFirst`.

### FR-GIT-11 · Refresh triggers and coalescing
- **Statement:** Kite shall refresh the git status on every (debounced) file system event under the project,
  including changes at the repository root when `.git` is a file, and whenever the app becomes active. Refreshes
  are coalesced: at most one `git status` is in flight, and any number of requests during it cause exactly one
  follow-up.
- **Rationale:** PROMPT: "Auto-refresh on file changes (debounced)"; DECISIONS 2026-10-29 "Step 5" (a `.git` file
  produces no metadata events).
- **Acceptance:** (1) Any event requests a refresh. (2) A burst of requests during a running status gives one
  follow-up. (3) Changes appear in the panel within 1 s (NFR-PERF-03). (4) Becoming active requests a refresh.
- **Source:** PROMPT "Scope — IN" 6; DECISIONS 2026-10-29 "Step 5 FileSystemKit accepted"; `App/ViewModels/Window/Workspace/WorkspaceViewModel.swift`.
- **Verification hint:** `WorkspaceViewModelTests.swift::fileEventRefreshesGitAndOnlyTheAffectedLoadedFolder`;
  `GitPanelViewModelTests.swift::rapidRequestsWhileOneIsInFlightCauseExactlyOneFollowUp`;
  `WorkspaceLiveUpdateTests.swift::createRenameDeleteShowInTreeAndGitWithinOneSecond`. Point (4): code review
  (`App/Views/Window/Workspace/WorkspaceView.swift`, `didBecomeActiveNotification`); no test found.

### FR-GIT-12 · Read-only status reads
- **Statement:** Kite shall read the status with read-only git commands only (`rev-parse`, `status`, `check-ignore`),
  with `GIT_OPTIONAL_LOCKS=0`, so it never takes the index lock that the user's own git commands need. Phase 1 had no
  write at all; since step 29B, writes happen only from an explicit user action (FR-GIT-17 to FR-GIT-20), and the
  session baseline (FR-GIT-21) writes only unreferenced objects through a temporary index.
- **Rationale:** PROMPT: "Git panel (read-only)"; `CLAUDE.md §5` (destructive operations only from an explicit
  user action with confirmation).
- **Acceptance:** (1) The status read (`CLIGitService`, `CLIIgnoreChecker`) runs only these three subcommands. (2) Their environment sets
  `GIT_OPTIONAL_LOCKS=0`.
- **Source:** PROMPT "Scope — IN" 6; `CLAUDE.md §5`.
- **Verification hint:** `GitCommandInvocationTests.swift::probeAndStatusCalls`, `::checkIgnoreCall`,
  `::environmentIsInheritedSanitizedAndForced`; code review (grep of subcommands in `Packages/GitKit/Sources`).

### FR-GIT-13 · Unusual file names
- **Statement:** Kite shall show paths with spaces, a leading space, Unicode (including Vietnamese diacritics,
  emoji and combining marks), newlines and special characters exactly as stored, never unquoted or altered. Invalid
  UTF-8 in a path fails the whole status with `parseFailed`.
- **Rationale:** `CLAUDE.md §5`: "files with spaces/unicode/newlines in names".
- **Acceptance:** The parser, and the service against a real repository, return these names byte for byte.
- **Source:** `CLAUDE.md §5`; PROMPT "Acceptance criteria"; DECISIONS 2026-10-29 "Step 3 GitKit parser accepted".
- **Verification hint:** `GitStatusParserPathTests.swift::pathWithSpaces`, `::pathWithLeadingSpace`, `::vietnameseDiacritics`,
  `::emoji`, `::newlineInName`, `::specialCharactersAreNotUnquoted`, `::pathStartingWithCombiningMark`;
  `CLIGitServicePathTests.swift::unusualFileNames`; `GitStatusParserMalformedTests.swift::invalidUTF8InPath`.

### FR-GIT-14 · Submodules
- **Statement:** Kite shall recognise submodule entries in the status (`GitFileChange.isSubmodule`).
- **Rationale:** `CLAUDE.md §5`: "Handle … submodules".
- **Acceptance:** (1) A submodule record is parsed with the flag set. (2) A modified submodule in a real repository
  is flagged. The panel does **not** show submodules differently from files (no use of `isSubmodule` in `App/`).
- **Source:** `CLAUDE.md §5`.
- **Verification hint:** `GitStatusParserChangeTests.swift::submoduleFlag`; `CLIGitServiceStateTests.swift::modifiedSubmoduleIsFlagged`;
  UI distinction: not built.

### FR-GIT-15 · Git process environment
- **Statement:** Kite shall run git found on the resolved environment's PATH, with that environment plus
  `GIT_TERMINAL_PROMPT=0` and `LC_ALL=C`. It removes `GIT_DIR`, `GIT_WORK_TREE`, `GIT_INDEX_FILE`,
  `GIT_COMMON_DIR`, `GIT_OBJECT_DIRECTORY` and `GIT_NAMESPACE`, so git always inspects the opened folder.
- **Rationale:** `CLAUDE.md §5` (required variables); DECISIONS 2026-10-29 "Step 4" (variables that redirect git
  to another repository).
- **Acceptance:** (1) The variables are set and stripped as stated. (2) Without `readOnly`, `GIT_OPTIONAL_LOCKS` is
  not overridden. (3) When git is not on PATH, `.gitNotFound` is thrown and nothing is run.
- **Source:** `CLAUDE.md §4`, `§5`; DECISIONS 2026-10-29 "Step 4 GitKit service accepted".
- **Verification hint:** `GitCommandInvocationTests.swift::environmentIsInheritedSanitizedAndForced`,
  `::environmentWithoutReadOnlyHasNoOptionalLocksOverride`; `GitServiceFailureTests.swift::missingGitNeverRunsAProcess`.

### FR-GIT-16 · Diff tabs
- **Statement:** A Changes row shall open its diff as an editor tab (ADR 0039): one tab per file and side, a single
  click opens a preview that the next one replaces, ↩ or a double-click pins it, the tab follows its file between
  sides as the status changes, and diff tabs are not restored at relaunch. The diff shows unified or split, ⌥↓ / ⌥↑
  move between hunks without wrapping (also from the Changes list), and binary, mode-only, rename, conflicted and too
  large (`GitKitLimits.diffMaxLines`, `diffMaxOutputBytes`) files get their own states.
- **Rationale:** Step 29B; `docs/design/git/spec.md` §7.
- **Acceptance:** As stated. Spec deviations: `docs/slp/reviews/29B-git-ui.md`.
- **Source:** DECISIONS 2026-11-07 "Step 29B merged"; ADR 0039; `App/ViewModels/Editor/EditorTabsViewModel+Diff.swift`,
  `DiffTabViewModel.swift`, `App/Models/Git/Diff/DiffContentBuilder.swift`, EditorKit `Diff/`.
- **Verification hint:** `DiffTabsTests.swift`, `DiffStoryTests.swift`, `DiffContentBuilderTests.swift`,
  `DiffRealEventTests.swift`, `DiffHunkNavigatorTests.swift`, `CLIGitDiffServiceTests.swift`.

### FR-GIT-17 · Staging and unstaging
- **Statement:** The Changes panel shall stage and unstage files from the row buttons, the section links, the context
  menu and Space; the row moves before git runs and moves back if git fails. ⌘A selects the last row's section, ↩
  opens or pins the diff. Paths go to git through stdin, NUL separated.
- **Rationale:** Step 29B; `docs/design/git/spec.md` §4.
- **Acceptance:** As stated, also on an unborn branch, during a merge, and for renames.
- **Source:** DECISIONS 2026-11-07 "Step 29B merged"; `App/ViewModels/Git/GitChangesViewModel*.swift`,
  `Packages/GitKit/Sources/GitKit/CLIGitIndexService.swift`.
- **Verification hint:** `GitChangesViewModelTests.swift`, `GitChangesKeyTests.swift`, `GitChangesStoryTests.swift`,
  `GitChangesOptimistic*Tests.swift`, `CLIGitIndexServiceStagingTests.swift`.

### FR-GIT-18 · Discard behind a confirmation
- **Statement:** Discard shall run only from the destructive button of its confirmation card, which shows the line
  counts first. Tracked files are restored with `git restore --worktree`; untracked files go to the Trash, never
  deleted. Cancel, Esc, ↩ and any other card opener run nothing. Staged and conflicted rows offer no discard.
- **Rationale:** `CLAUDE.md §5` (destructive operations only from an explicit action with a confirmation); spec §5.
- **Acceptance:** As stated.
- **Source:** DECISIONS 2026-11-07 "Step 29B merged"; `GitChangesViewModel+Discard.swift`, `GitDiscardFlow.swift`.
- **Verification hint:** `GitChangesViewModelTests+Discard.swift`, `GitDiscardFlowTests.swift`,
  `CardsCloseEachOtherTests.swift::everyOpenerCancelsTheDiscardCardAndNothingIsDiscarded`, `GitChangesStoryTests.swift`,
  `GitChangesEditorDiscardTests.swift`.

### FR-GIT-19 · Commit and amend
- **Statement:** Kite shall commit with `git commit -F -` (message on stdin, the user's hooks run, never
  `--no-verify`) from ⌘↩ in the field or the list, with a 50/72 counter. Amend asks every time it is turned on (↩ does
  not confirm), is disabled for a pushed commit, an unborn branch or an operation in progress, and a HEAD that moved
  is not amended. During a merge `MERGE_MSG` fills an empty field and never replaces typed text. A missing identity
  shows a hint; hook output is shown as it came (capped), never parsed or logged. Success shows a toast and a line.
- **Rationale:** Step 29B; spec §6.
- **Acceptance:** As stated.
- **Source:** DECISIONS 2026-11-07 "Step 29B merged"; `App/ViewModels/Git/CommitViewModel*.swift`,
  `Packages/GitKit/Sources/GitKit/CLIGitCommitService.swift`.
- **Verification hint:** `CommitAmendTests.swift`, `CommitMergeMessageTests.swift`, `CommitViewModelTests.swift`,
  `CommitWindowTests.swift`, `CommitMessageMetricsTests.swift`, `CommitStoryTests.swift`.

### FR-GIT-20 · Branch popup: switch, create, stash and switch
- **Statement:** The branch button shall open an anchored, searchable popup (ADR 0037): ↩ switches (`git switch`), the
  create row or ⌘↩ creates (`git switch -c`, after `check-ref-format`); a merge or rebase in progress blocks both. A
  slow switch shows a progress card that Esc cancels. A refused switch lists the files; "Stash and switch"
  (`git stash push --include-untracked`) runs only after a confirmation and is not stopped halfway; a switch that
  fails after the stash says the stash is kept.
- **Rationale:** Step 29B; spec §1–§3.
- **Acceptance:** As stated.
- **Source:** DECISIONS 2026-11-07 "Step 29B merged"; ADR 0037; `App/ViewModels/Git/BranchPopupViewModel*.swift`,
  `Packages/GitKit/Sources/GitKit/CLIGitBranchService.swift`.
- **Verification hint:** `BranchPopupViewModelTests.swift`, `BranchSwitchFlowTests.swift`, `BranchPopupSwitchTests.swift`,
  `BranchStoryTests.swift`, `CardsCloseEachOtherTests.swift::theStashQuestionClosesAndNothingIsStashed`.

### FR-GIT-21 · Session baseline at AI session start
- **Statement:** When Kite starts an AI session in a tab (New AI Session, the coordinator), it shall take a baseline
  of the tab's repository: a git tree object of the working tree at that moment, tracked files as they are on disk
  plus untracked files that are not ignored. The baseline is written with a temporary `GIT_INDEX_FILE` (a copy of
  the user's index when one exists), `git add`, and `git write-tree`. It creates no ref, stash or commit and changes
  nothing in the user's index, worktree or refs; only unreferenced objects are written. The tree id is kept with the
  tab, in memory only. The typed command waits for the baseline up to `Timing.sessionBaselineHoldLimit`; a slower
  baseline, and the one taken when Kite first detects an agent the user started by hand, are marked "taken after the
  start".
- **Rationale:** ADE roadmap G2; DECISIONS 2026-11-25 "Session baseline as a tree object".
- **Acceptance:** (1) After a baseline, the user's index bytes, `git status --porcelain=v2 -z`, `git for-each-ref`,
  `git stash list` and the worktree are unchanged and the temporary index is removed. (2) Works with no commits yet,
  a detached HEAD, a merge in progress with conflicts, a submodule and a linked worktree. (3) A folder that is not a
  repository gets no baseline. (4) A slow baseline does not hold the command past the limit and is marked.
- **Source:** ADE roadmap G2; `CLAUDE.md §5`.
- **Verification hint:** `CLIGitSnapshotServiceTests.swift`, `CLIGitSnapshotStateTests.swift`,
  `CLIGitSnapshotUserStateTests.swift`, `GitSnapshotInvocationTests.swift`, `AISessionBaselineTests.swift`.

### FR-GIT-22 · Untracked files left out of a baseline
- **Statement:** A snapshot shall report every untracked, not ignored file it leaves out, with a reason
  (`GitSnapshotExclusionReason`): larger than `GitKitLimits.snapshotMaxFileBytes`, a nested repository, not a regular
  file, vanished between the listing and the size check, or unreadable. The same rule applies to the "now" snapshot.
  The session view shows one short notice with the count and the reasons (EN, VI). When the included untracked files
  exceed `GitKitLimits.snapshotMaxUntrackedFiles` or `snapshotMaxUntrackedBytes`, no baseline is taken and the reason
  is shown where the session view would be. Nothing is dropped silently (`CLAUDE.md §6`).
- **Rationale:** Hashing a large untracked tree (build output that is not ignored) would be slow and fill the object
  store with blobs nobody reviews; the user must still know what the review does not cover.
- **Acceptance:** (1) A file over the limit, a nested repository and a vanished path are each reported with their
  reason. (2) Too many or too large untracked files give `GitError.snapshotTooLarge` and the readable reason. (3) The
  notice counts by reason. Note: `git ls-files --others` does not list FIFOs, so a FIFO is never selected; the
  `notARegularFile` reason is covered through the selection.
- **Source:** ADE roadmap G2; Supervisor 2026-11-25 (no silent drops).
- **Verification hint:** `CLIGitSnapshotExclusionTests.swift`, `CLIGitSnapshotFilesTests.swift`,
  `SessionExclusionTextTests.swift`.

### FR-GIT-23 · Session changes list ("This session")
- **Statement:** When the session target (the selected terminal tab when it has a baseline in the panel's repository,
  else the AI tab whose baseline is newest) exists, the Changes panel shall offer "All changes" and "This session". "This session" lists the files that
  differ between the baseline and a fresh snapshot of now (`git diff-tree -r -z --name-status --find-renames`), in
  git's order, refreshed on the panel's refresh triggers. Rows are read-only: no stage, unstage or discard. A click
  opens the file's session diff (FR-GIT-24). With nothing changed it says "No changes since this session started".
  It says when the baseline was taken after the start, when files were left out (FR-GIT-22), and when another AI
  tab of the same window and repository has a live baseline, so changes may include that session's.
- **Rationale:** ADE roadmap G2: review the agent's work, not the whole dirty tree mixed with the user's own edits.
- **Acceptance:** (1) An edit made before the baseline is not listed; one made after is. (2) Added, deleted, renamed
  and untracked-then-added files are listed with their kind. (3) Names with spaces, unicode and newlines are exact.
  (4) No target: the control is hidden and the panel shows all changes. (5) The notices appear in the cases stated.
- **Source:** ADE roadmap G2.
- **Verification hint:** `GitNameStatusParserTests.swift`, `CLIGitSnapshotServiceTests.swift`,
  `SessionChangesViewModelTests.swift`, `SessionTargetChoiceTests.swift`, `SessionChangesStoryTests.swift`.

### FR-GIT-24 · Session diff tab
- **Statement:** A session row shall open a diff tab (ADR 0039) comparing the file in the baseline tree with the file
  in the "now" tree (`git diff <base> <now> -- <path>`); the tab's tag reads "session diff".
- **Rationale:** Reuse the diff tab and its views; diffing two trees covers untracked files, which a tree-vs-worktree
  `git diff` does not.
- **Acceptance:** (1) Modified, added (untracked at start or created later) and deleted files show their diff. (2)
  Sizes come from `cat-file -s <tree>:<path>`.
- **Source:** ADE roadmap G2; ADR 0039.
- **Verification hint:** `CLIGitDiffTreesTests.swift`, `SessionChangesViewModelTests.swift`.

### FR-GIT-25 · Review Session Changes command
- **Statement:** Kite shall offer "Review Session Changes" in the Git menu, bound in `ShortcutRegistry` for every
  preset: it shows the Changes tool window with "This session" selected. Without a target it is disabled, and its
  help says why (not a git repository, baseline too large, baseline failed, baseline still being taken, no AI
  session).
- **Rationale:** ADE roadmap G2 entry points.
- **Acceptance:** (1) The command selects the filter and shows the panel. (2) Each disabled reason is shown. (3) The
  binding has no conflict in any preset.
- **Source:** ADE roadmap G2.
- **Verification hint:** `ReviewSessionChangesShortcutTests.swift`, `SessionChangesViewModelTests.swift`.

### FR-GIT-26 · Worktree list, add and branch name rules
- **Statement:** GitKit shall implement `GitWorktreeManaging` (CoreKit): the worktrees from
  `git worktree list --porcelain -z` (a pure parser: main, linked, bare, detached, locked with or without a reason,
  prunable, odd paths, SHA-256 ids); the context of a folder (main worktree, current branch or detached commit,
  submodule, existing branches and folders, a suggested free name `ai-session-<n>`); pure branch name rules with
  `git check-ref-format --branch` semantics and collisions with existing branches (case-insensitively, also `a` vs
  `a/b`) and folders; and `addWorktree` running `git worktree add -b <branch> <path> HEAD` with `<path>` =
  `<parent of the main worktree>/<main folder>-worktrees/<slug>`, then recording the start branch as
  `branch.<branch>.kiteBase`. Refused with a typed, localized error: not a repository, a submodule, no commits, an
  existing target folder, an invalid or colliding name. If the base cannot be recorded after the add, the worktree
  counts as created (`.worktreeBaseNotRecorded`).
- **Rationale:** ADE roadmap G5; ADRs 2026-11-25 "worktree in a `<repo>-worktrees` sibling folder" and "`kiteBase`".
- **Acceptance:** (1) the parser per fixture; (2) the name rules agree with git; (3) add from a normal repo, from a
  linked worktree (next to the main one), detached, bare, names with spaces and unicode; (4) each refusal creates
  nothing; (5) the failed base record.
- **Source:** brief G5; `Packages/CoreKit/Sources/CoreKit/GitWorktreeManaging.swift`,
  `Packages/GitKit/Sources/GitKit/CLIGitWorktreeService.swift`, `GitWorktreeListParser`, `GitBranchNameRules`.
- **Verification hint:** `GitWorktreeListParserTests`, `GitBranchNameRulesTests`, `GitBranchNameRulesGitAgreementTests`,
  `CLIGitWorktreeServiceAddTests`, `CLIGitWorktreeServiceRepositoryKindTests`, `GitWorktreeInvocationTests`,
  `GitWorktreeRemovalInvocationTests::aFailedBaseRecordThrowsBaseNotRecordedAfterTheAdd`.

### FR-GIT-27 · Remove Worktree… with a confirmation that names the loss
- **Statement:** Git → Remove Worktree… and the rail tile's context menu shall check the worktree and show one dialog:
  refused for the main or a locked worktree (with its reason); a confirmation naming the folder and the kept branch
  when clean and merged; a refusal naming the changed files and unmerged commits when not, whose "Remove Anyway…"
  opens a second dialog naming what is lost. The service runs `git worktree remove` only when the consent
  (`GitWorktreeRemovalConsent`: clean, keeping unmerged commits, discarding changes) equals the fresh check's;
  `--force` only for discarding changes. The project is closed first through its close guard (Cancel removes
  nothing; a window that never answers ends after a named bound with a readable error). No branch is ever deleted.
- **Rationale:** `CLAUDE.md §5` destructive operations; brief G5; ADR 2026-11-25 (removal consent).
- **Acceptance:** (1) the decision table; (2) only the second dialog removes past changes or unmerged commits; (3)
  `--force` only when dirty and confirmed; a consent that no longer matches runs nothing; (4) cancel on any dialog
  removes nothing; (5) the close guard and its bound; (6) the texts EN and VI.
- **Source:** brief G5; `App/ViewModels/Git/WorktreeRemovalViewModel.swift`,
  `Packages/GitKit/Sources/GitKit/CLIGitWorktreeService+Removal.swift`.
- **Verification hint:** `WorktreeRemovalTests`, `WorktreeRemovalHostedTests`, `WorktreeProjectCloserTests`,
  `WorktreeTextTests`, `CLIGitWorktreeServiceRemovalTests`, `GitWorktreeRemovalInvocationTests`, `GitWorktreeModelTests`.

### FR-GIT-28 · Changes "Against <base>" for a linked worktree
- **Statement:** For a linked worktree the Changes panel shall offer a third view, "Against <base>", next to "All
  changes" and "This session", in a compact pull-down whose title is the current choice (three chips do not fit at
  Extra Large in the narrowest sidebar). It lists the changes from the merge-base of the base branch
  (`kiteBase`, else the main worktree's branch) and HEAD to now (FR-GIT-23's machinery), rows read-only, opening the
  same diff tabs (FR-GIT-24); a notice names the base and the merge-base short id. No base (deleted, unrelated
  history, the main worktree): the choice is not offered and a shown view falls back to "All changes". Hidden for
  projects that are not linked worktrees.
- **Rationale:** ADE roadmap G5 ("G2 must offer a diff of the worktree branch against its base branch").
- **Acceptance:** (1) `baseTree(of:)` with commits on both sides, base deleted, detached, unrelated; (2) the list,
  refresh and fallback; (3) the control fits every sidebar and has an accessibility label; (4) one click opens the
  pull-down and picks within the budget; (5) render light and dark.
- **Source:** brief G5-C; `Packages/GitKit/Sources/GitKit/CLIGitWorktreeService+BaseTree.swift`,
  `App/ViewModels/Git/BaseChangesViewModel.swift`, `App/Views/Git/Changes/ChangesFilterMenu.swift`.
- **Verification hint:** `CLIGitWorktreeServiceBaseTreeTests`, `BaseChangesViewModelTests`, `ChangesFilterFitTests`,
  `WorktreeLatencyHostedTests`, `BaseChangesSnapshotTests`.
---

## TERM — Terminal

### FR-TERM-01 · Login shell in the project root
- **Statement:** Kite shall start each terminal session with the user's resolved login shell, as a login shell
  (argv[0] prefixed with `-`), with the resolved login-shell environment, in the project root.
- **Rationale:** PROMPT: "starts in the project root using the resolved shell + environment"; `CLAUDE.md §4`.
- **Acceptance:** (1) The shell's `pwd` is the project root. (2) The environment reaches the shell. (3) A `PATH`
  entry that the login shell's rc file adds (a marker tool in a temp `HOME`) is in the captured environment and
  reaches a real in-app session: `command -v <marker tool>` there matches `$SHELL -l -i -c`, even after the rc file
  is emptied, and `pwd -P` is the project folder.
- **Manual check (not automated):** on the user's machine, `which claude`, `which node` and `git --version` in a Kite
  terminal match the user's own Terminal.
- **Source:** PROMPT "Scope — IN" 5 and "Acceptance criteria"; `CLAUDE.md §4`; DECISIONS 2026-10-29 "Step 7c".
- **Verification hint:** `TerminalTabsViewModelTests.swift::configurationUsesProjectRootAndFontFromSettings`;
  `TerminalEnvironmentMatchTests.swift::inAppTerminalMatchesLoginShell` (machine-independent since 2026-10-30: a
  temp HOME whose rc files put a marker tool on PATH; the in-app session resolves it like `$SHELL -l -i -c` and starts
  in the project folder). That `node`, `claude` and `git` resolve on the user's own machine, and that `claude` runs
  interactively: manual (pending).

### FR-TERM-02 · Terminal environment variables
- **Statement:** Kite shall pass the captured variables unchanged, and add `TERM=xterm-256color` and
  `COLORTERM=truecolor` (these override captured values). If `LANG` is missing, it sets `LANG=<ll>_<RR>.UTF-8` from
  the locale; when the locale has no two-letter region, it sets `LC_CTYPE=UTF-8` instead (only if missing).
  Configuration overrides win over everything.
- **Rationale:** Programs like `claude` need a capable terminal type and a UTF-8 locale.
- **Acceptance:** As stated; entries are passed to the session sorted.
- **Source:** `docs/slp/STATE.md` (design choice: `TERM`/`COLORTERM`); `Packages/TerminalKit/Sources/TerminalKit/TerminalEnvironmentBuilder.swift`.
- **Verification hint:** `TerminalEnvironmentBuilderTests.swift::addsTermAndColorTermOverridingCapturedValues`,
  `::preservesEveryCapturedVariable`, `::overridesWinOverEverythingIncludingTerm`, `::derivesLangFromLocaleWhenMissing`,
  `::keepsLangWhenPresent`, `::regionlessLocaleSetsCharacterTypeOnly`, `::regionlessLocaleKeepsExistingCharacterType`,
  `::nonISORegionIsNotUsedForLang`, `::entriesAreSortedKeyValuePairs`.

### FR-TERM-03 · First tab after the environment is ready
- **Statement:** Kite shall show "Loading your shell environment…" in the terminal panel until the environment is
  resolved, then open the first tabs automatically, once: the project's remembered tabs (FR-TERM-18), or, when none
  are remembered or Restore terminal tabs is off, exactly one tab in the project root.
- **Rationale:** Sessions need the resolved environment (resolved once, DECISIONS 2026-10-29 "Step 2").
- **Acceptance:** (1) While loading, there are no tabs and the loading state is shown. (2) When ready, exactly one
  tab opens (nothing remembered), even if activation runs again. (3) Remembered tabs also wait for the environment.
- **Source:** DECISIONS 2026-10-29 "Step 2 ProcessKit accepted"; `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel.swift`,
  `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel+Restore.swift`.
- **Verification hint:** `TerminalTabsViewModelTests.swift::loadingThenReadyOpensExactlyOneFirstTab`;
  `TerminalTabsRestoreTests.swift::toggleOffOpensOneTabAndForgetsTheProject`.

### FR-TERM-04 · New tab (⌘T)
- **Statement:** Kite shall open a new terminal tab with ⌘T (Terminal menu "New Terminal Tab") and with the tab
  bar's "+" button. The new tab is appended and selected. The command is disabled until the environment is ready.
  The "+" button sits right after the last tab (tooltip "New Tab (⌘T)", shortcut text from `ShortcutRegistry`); when
  the tabs overflow they scroll at their minimum width in a viewport of whole pills and "+" stays visible right after
  it. Overflow buttons list the hidden tabs on the side they are hidden: "«N" (tooltip / VoiceOver "N more tabs on
  the left", VI "N tab khác bên trái") and "»N" ("N more tabs", VI "N tab khác"), each menu listing that side's tabs
  in strip order. The left button has a slot of its own before the viewport only when the room left after the
  viewport's whole pills holds a button (the slot stays while nothing is hidden on the left, so the pills do not
  move); otherwise one button after the viewport serves both sides: "«N" when all hidden tabs are on the left, and
  "»N" with N the tabs hidden on both sides when there are some on each (tooltip / VoiceOver "L more tabs on the left
  and R more tabs on the right", VI "L tab khác bên trái và R tab khác bên phải"; its menu lists the left tabs, a
  divider, the right tabs). Every button label (one chevron and one number) stays inside its 24 pt slot with at least
  the strip's pill gap clear on each side at every text size; a two-digit count shrinks to fit. The strip's first
  drawing already rests on the selected pill (whole, clear of the fades where possible) with the buttons counting the
  tabs hidden there; it does not scroll there afterwards. A later selection (a click, the overflow menu, a key)
  scrolls the strip to its pill in the next layout pass, not animated (an animated scroll advances only with display
  frames, which stop while the display sleeps); the selection plate still moves to the pill. While the pointer is in
  the header, the inline pills keep the widths they had when it came in (the Chrome rule, UX1-07, UX1-08): a title
  change does not re-flow the strip (a longer title truncates in its slot), and after a close the next pill moves into
  the closed pill's slot at its width, so its × lands under the still pointer; its hover is re-evaluated from the
  pointer's location, so a second click without moving closes it. A tab opened meanwhile takes its natural width; the
  widths are released (one smooth re-flow) when the pointer leaves the header or the kept widths no longer fit.
  A click on a pill or on "+" acts also when it brings the window back from another app (UX1-12, macOS 15 and
  later); a click in the terminal itself then only activates the window, so it never types, places a caret or
  selects.
- **Rationale:** PROMPT: "Multiple tabs (new ⌘T …)"; UX1-07 (pills and buttons moved under an aimed click while
  Claude Code rewrote a title).
- **Acceptance:** (1) Exactly one ⌘T menu item exists. (2) New tabs go at the end and are selected. (3) The
  command is disabled while `canCreateTab` is false. (4) In overflow the buttons list exactly the hidden tabs, each
  on its side, for tabs hidden on the left, on the right and on both sides; the viewport keeps its whole pills
  (no pill lost to the left slot); labels EN and VI; one button for both sides shows "»N" with N = left + right.
  (5) On its first layout pass (no run-loop turn) an overflowing strip shows the selected pill whole, first, middle
  or last, at the minimum and a wide header, and draws as it settles; a later selection scrolls to its pill and then
  draws as a strip first shown with it; every offset seen on the way is the old or the new resting one (also for a
  selection made inside an animation). (6) Every label "«N"/"»N" (N 1–99, EN and VI, Small … Extra Large) measures
  within the slot minus `Layout.terminalOverflowLabelInset` on each side, the slot overlaps no pill, and in the
  hosted strip the drawn label keeps that inset (one- and two-digit counts, first/middle/last selected).
- **Source:** PROMPT "Scope — IN" 5; `App/Commands/TerminalCommands.swift`.
- **Verification hint:** `TerminalTabsViewModelTests.swift::newTabsAreAppendedAndSelected`;
  `TerminalMenuTests.swift::exactlyOneCommandTItem`; `ShortcutRegistryTests.swift::commandTOpensTerminalTab`;
  `TerminalTabStripLayoutTests.swift`; `NewTabHelpTextTests.swift`; `TerminalTabStripOverflowTests.swift`,
  `TerminalTabOverflowButtonTests.swift`, `TerminalTabOverflowDirectionTests.swift`,
  `TerminalTabStripFirstLayoutTests.swift`, `TerminalTabOverflowLabelFitTests.swift`,
  `TerminalTabOverflowLabelInkTests.swift` (all); renders `p-tabs-overflow-*` (rows: first, middle and last pill
  selected; byte-identical across runs); first click (UX1-12):
  `FirstClickChromeHostedTests.swift::thePillsAndNewTabTakeTheFirstClickAndThePillSelects`,
  `::theTerminalDoesNotTakeTheFirstClick`, `::theEditorTextDoesNotTakeTheFirstClick`.

### FR-TERM-05 · Switching tabs keeps sessions
- **Statement:** Kite shall keep every tab's session and view alive while another tab is selected. Only the
  selected tab is visible, accepts clicks and is exposed to accessibility.
- **Rationale:** Switching tabs must not restart shells (`docs/slp/STATE.md` design choice).
- **Acceptance:** (1) Selecting another tab keeps the same session and view objects. (2) Non-selected containers
  are hidden. (3) Selecting an unknown tab ID changes nothing.
- **Source:** `docs/slp/STATE.md` ("Terminal tab views are kept alive when switching tabs").
- **Verification hint:** `TerminalTabsViewModelTests.swift::switchingTabsKeepsSessionsAndViews`, `::selectingUnknownTabChangesNothing`;
  `TerminalHostContainerViewTests.swift::switchingTabsKeepsTheSameHostedViews`, `::nonSelectedContainerIsHidden`.

### FR-TERM-06 · Close tab (⌘W) and focus routing
- **Statement:** Kite shall have exactly one ⌘W menu item. It closes the selected terminal tab while a terminal
  view has keyboard focus and a tab exists; otherwise it closes the window (system Close). With no window it is
  disabled. Each tab also has a close button. Closing a tab terminates its session, and a selected tab passes the
  selection to its neighbour. Closing the last tab shows the "No Terminal Tabs" state with a way to open one.
  Before ending a session whose shell runs anything besides itself (a foreground program such as `claude` or
  `npm run dev`, or, since FIXBASICS 2026-12-09, a background, stopped or waited-for job: `sleep 300 &`), Kite asks
  "Do you want to terminate running processes in this tab / this window / this project / all windows?" (Terminate /
  Cancel) when closing a tab (× or ⌘W), closing a project window, Close Project on one of several projects in a
  window (FR-PRJ-10), or quitting; an idle shell (or a tab without a running shell)
  closes at once. Window close and quit ask one terminal question listing the busy tabs (quit: of all windows), then
  the unsaved-changes questions (FR-EDIT); Cancel at the terminal question stops the close or quit.
- **Rationale:** PROMPT: "close ⌘W when terminal focused"; DECISIONS 2026-10-29 "Step 7c" (⌘W clash with the
  system Close). With project windows (ADR 0023: one window per project until step 42c; since 42c a window holds
  several projects, FR-PRJ-10), the item acts on the key window: the terminal tabs of its active project
  (`\.terminalTabs` is published by the shown project), else it closes that window, which ends the terminal sessions
  of all its projects (FR-TERM-15).
- **Acceptance:** (1) The router gives close tab / close window / none as stated. (2) Exactly one ⌘W item. (3)
  Closing calls `terminate()` once. (4) The neighbour is selected; closing an unselected tab keeps the selection.
  (5) After the last tab closes, a new tab can be opened. (6) The route is evaluated again at click time.
  (7) An idle tab closes without a question; an exited tab closes without probing; a busy tab asks with its process
  names, Cancel keeps tab and session, Terminate closes and terminates once (× and ⌘W alike). (8) A window with idle
  tabs only closes without a question; a busy window asks once, listing only the busy tabs; busy and dirty asks the
  terminal question first, then the unsaved one, and Cancel at the first skips the second. (9) Quit with nothing
  dirty and no running session terminates at once; busy tabs in several windows give ONE question; Cancel cancels
  the quit. (10) The foreground process is detected without shell-outs and off the main thread.
  Known limitation: only the terminal's **foreground** process group counts as running. Background jobs (`cmd &`, or
  ⌃Z then `bg`) are not detected: once the prompt is back the tab reads as idle, so closing it, its window or quitting
  asks no question, and the shell's hang-up ends those jobs. `exec program` reads as idle too (same pid as the shell).
  Source: `LibprocForegroundProcessInspector` doc comment; review 24 finding R10 (Supervisor: document only).
- **Source:** PROMPT "Scope — IN" 5; DECISIONS 2026-10-29 "Step 7c terminal UI accepted"; DECISIONS 2026-10-30
  "User decisions on step-17 open items" (F10c); ADR 0018 amendment "confirm before ending running processes".
- **Verification hint:** `CloseCommandRouterTests.swift::focusedTerminalWithTabsClosesTab`, `::unfocusedTerminalClosesWindow`,
  `::noTabsClosesWindow`, `::noWindowRoutesToNone`; `TerminalMenuTests.swift::exactlyOneCommandWItem`;
  `TerminalTabsViewModelTests.swift::closeTerminatesOnceAndSelectsNeighbour`, `::closingUnselectedTabKeepsSelection`,
  `::closingLastTabLeavesNoTabsAndAllowsNewTab`; `TerminalTabCloseConfirmationTests.swift` (all);
  `TerminalWindowCloseConfirmationTests.swift` (all); `TerminalTerminationPrompterTests.swift`,
  `TerminalTerminationPromptTests.swift`, `TerminalLocalizationTests.swift::terminationDialogKeysHaveEnglishAndVietnamese`;
  TerminalKit `ForegroundActivityTests.swift`, `LibprocForegroundProcessInspectorTests.swift`. Live ⌘W focus
  routing, the live menu label and the live dialog: manual (pending).

### FR-TERM-07 · Keyboard focus
- **Statement:** Kite shall make the terminal view first responder when its tab is selected or appears, and track
  whether keyboard focus is inside a terminal view (the view or any subview).
- **Rationale:** ⌘W routing (FR-TERM-06) depends on knowing where the focus is.
- **Acceptance:** (1) Selecting a tab makes its view first responder. (2) Focus in a subview counts as terminal
  focus. (3) The view model's `isTerminalFocused` follows the reports.
- **Source:** DECISIONS 2026-10-29 "Step 7c"; `App/Views/TerminalHostContainerView.swift`.
- **Verification hint:** `TerminalHostContainerViewTests.swift::selectingMakesHostedViewFirstResponder`,
  `::reportsFocusOfHostedViewAndItsSubviews`; `TerminalTabsViewModelTests.swift::focusTracking`. The KVO path with a
  live window: manual (`docs/slp/reports/07c-terminal-ui.md`).

### FR-TERM-08 · Tab title
- **Statement:** Kite shall title each tab with the session title. It starts as the shell's name and follows
  OSC 0/2 title changes. A tab without a session shows a default title. The pill (and the overflow menu) shows a
  *display title*: the tab's custom name (FR-TERM-17) if it has one, else the session title with a leading
  "<shell> — " removed when <shell> is the tab's own shell name ("zsh — Packages" shows "Packages"; "claude — Kite"
  stays whole); nothing left shows the shell's name. A long display title is truncated at its tail. The full session
  title is the pill's tooltip while it says more than the pill (a dropped prefix, a custom name) or the title is
  truncated; a title shown in full gets no tooltip (UX1-15). It is always part of its VoiceOver label (after the custom name, if any). The title text keeps
  the theme's text contrast in a window that is not key: only the pill's marks and close button dim there, and the
  selected title steps down from `Label` to `SecondaryLabel`.
- **Rationale:** Tabs need to be told apart; a repeated shell prefix and pale titles made them hard to tell apart
  (step 43 A2, A3).
- **Acceptance:** (1) The initial title is the shell name. (2) An OSC 2 sequence changes it, sanitized and capped
  (NFR-SEC-11). (3) The tab title follows the session. (4) The display title drops only the tab's own shell prefix
  (names or paths, unicode) and never shows an empty title. (5) The tooltip shows the full session title, only when it adds to what the pill shows (UX1-15). (6) The
  title reaches 4.5:1 (High Contrast 7:1) on the panel, the hover plate and the selected chip in every theme, light
  and dark, key and not key.
- **Source:** as built (`Packages/CoreKit/Sources/CoreKit/TerminalSession.swift`, `App/ViewModels/Terminal/Tabs/TerminalTab.swift`,
  `App/Models/Terminal/TabStrip/TerminalTabDisplayTitle.swift`, `App/Models/Terminal/TabStrip/TerminalPillTitleLook.swift`);
  `docs/slp/briefs/43-peer-1.md`.
- **Verification hint:** `TerminalTitleSequenceTests.swift` (all); `TerminalTabsViewModelTests.swift::titleFollowsSessionTitle`;
  `TerminalTabDisplayTitleTests.swift` (all); `TerminalTabRenameTests.swift::displayTitleDropsTheTabsOwnShellPrefix`;
  `TerminalPillTitleContrastTests.swift` (all); renders `p-tabs-rename-*`, `p-tabs-*`, `ai-strip-*`.

### FR-TERM-09 · Exit status and Restart
- **Statement:** When a tab's shell ends, Kite shall keep the tab and show how it ended: "Process exited with code
  N.", "Process was terminated by signal N." or "Process ended with an unknown status.". It also shows a Restart
  button that starts a new session in the same tab (same ID and position).
- **Rationale:** PROMPT: "process exit is shown in the tab".
- **Acceptance:** (1) The exit code or signal is decoded from the raw wait status. (2) `onExit` fires exactly once.
  (3) The three texts differ. (4) Restart keeps the tab's slot, starts a new session and clears the exit status.
- **Source:** PROMPT "Scope — IN" 5.
- **Verification hint:** `TerminalTabsLifecycleTests.swift::exitStatusIsShownInTheTab`, `::exitTextsDifferPerKind`,
  `::restartKeepsTabSlotAndStartsNewSession`; `KiteSessionExitTests.swift::naturalExitReportsTheStatusOnceOnTheMainActor`;
  `WaitStatusTests.swift::decodesRawStatus`, `::exitSevenIsNotReportedAsRawWord`, `::nilIsUnknown`.

### FR-TERM-10 · Copy, paste, select all
- **Statement:** Kite shall support copy, paste and select all in the terminal through the standard Edit menu
  actions (⌘C, ⌘V, ⌘A).
- **Rationale:** PROMPT: "Copy/paste/select-all work".
- **Acceptance:** (1) The terminal view responds to the standard edit selectors. (2) With a real selection, the
  Edit menu items work.
- **Source:** PROMPT "Scope — IN" 5.
- **Verification hint:** `GridCopyTests.swift`. Use through the Edit
  menu with a real selection: manual (pending, `docs/slp/reviews/07c-terminal-ui.md`).

### FR-TERM-11 · Resize
- **Statement:** Kite shall resize the terminal with its pane, so that a larger frame gives more columns and rows.
- **Rationale:** PROMPT: "resize works".
- **Acceptance:** (1) The hosted view autoresizes to its container. (2) A larger frame gives more columns and rows.
- **Source:** PROMPT "Scope — IN" 5.
- **Verification hint:** `TerminalHostContainerViewTests.swift`. Live panel resize:
  manual (pending).

### FR-TERM-12 · Terminal font from Settings
- **Statement:** Kite shall take the terminal font from Settings: `terminal.fontName` (`nil` means the system
  monospaced font) and `terminal.fontSize`. They are read for every new session. A font name that is not installed
  falls back to the monospaced system font at the same size.
- **Rationale:** `CLAUDE.md §4`: "Terminal/editor font comes from Settings, not a literal".
- **Acceptance:** (1) The configuration uses the stored size and name. (2) A `nil` name uses the system monospaced
  font. (3) A missing font falls back and keeps the size. (4) An existing font is used.
- **Source:** `CLAUDE.md §4`.
- **Verification hint:** `TerminalTabsViewModelTests.swift::configurationUsesProjectRootAndFontFromSettings`,
  `::nilFontNameUsesSystemMonospacedFont`.

### FR-TERM-13 · No usable shell
- **Statement:** When no usable login shell exists (`ShellEnvironment.shell == nil`), Kite shall start no session
  and show `TerminalError.noUsableShell` ("No usable shell was found. …") in the tab. There is no hardcoded fallback
  shell.
- **Rationale:** DECISIONS 2026-10-29 "Step 2": `shell` is `URL?` and `nil` must show a readable error; `CLAUDE.md §4`.
- **Acceptance:** (1) No process is spawned. (2) The tab shows the error.
- **Source:** DECISIONS 2026-10-29 "Step 2 ProcessKit accepted"; `CLAUDE.md §4`.
- **Verification hint:** `TerminalTabsLifecycleTests.swift::noUsableShellStartsNoSessionAndShowsError`;
  `KiteSessionStartTests.swift::missingShellThrowsNoUsableShell`.

### FR-TERM-14 · Start errors in the tab
- **Statement:** When a session cannot start (working directory missing, spawn failed, or a view that is not an
  `NSView`), Kite shall show the typed error in that tab ("Terminal Unavailable" + message) with a Retry button
  that tries again in the same tab.
- **Rationale:** `CLAUDE.md §6`; DECISIONS 2026-10-29 "Step 6" (cast with `as? NSView`, typed error on failure).
- **Acceptance:** (1) `startFailed` and `workingDirectoryMissing` are shown in the failing tab only. (2) A view
  that is not an `NSView` gives `TerminalPanelError.unsupportedView`. (3) Nothing is spawned for a missing or
  non-directory working directory.
- **Source:** `CLAUDE.md §6`; DECISIONS 2026-10-29 "Step 6 TerminalKit accepted".
- **Verification hint:** `TerminalTabsLifecycleTests.swift::startFailureIsShownInThatTab`, `::unsupportedViewIsATypedError`;
  `KiteSessionStartTests.swift::missingDirectoryThrowsWorkingDirectoryMissing`.

### FR-TERM-15 · Session lifetime
- **Statement:** Kite shall keep terminal sessions running while their tab and their project are open (also while
  another project of the window is shown). When a project window closes (the window's will-close notification, not a
  view disappearing), it ends every session of the workspaces of that window's projects and no other; Close Project
  ends that project's. When the app quits, it ends the sessions of every workspace. A session is
  started at most once; `terminate()` before `start()` does nothing.
- **Rationale:** User decision 2026-10-30 (one window per project, ADR 0023, until step 42c; a window holds several
  projects since): a closed project's shells must not keep running unseen. This replaces DECISIONS 2026-10-29 "Step 7c" (closing the single window kept sessions alive).
- **Acceptance:** (1) Workspace teardown terminates every session. (2) Closing window A terminates A's sessions
  only. (3) The app's will-terminate notification closes every workspace (`WorkspaceRegistry.prepareForTermination`).
  (4) A second `start()` spawns no second process.
- **Source:** user decision 2026-10-30; ADR 0018 (amended), ADR 0023; DECISIONS 2026-10-29 "Step 6 TerminalKit
  accepted".
- **Verification hint:** `TerminalTabsLifecycleTests.swift::teardownTerminatesEverySession`,
  `::closingOneProjectWindowEndsOnlyItsTerminals`; `WorkspaceRegistryTests.swift::closingAEndsOnlyItsTerminalsAndDropsItFromTheList`,
  `::terminationEndsEverySessionAndKeepsTheList`;
  `KiteSessionExitTests.swift::terminateEndsARunningCommandOnceAndReapsTheShell`.
  Live window close: report 09.

### FR-TERM-16 · Terminal font changes apply live
- **Statement:** When the terminal font family or size changes in Settings, Kite shall apply the new font to every
  open terminal session of every window at once, and new tabs shall start with it. A font that is not installed
  falls back to the monospaced system font at the chosen size. The size is clamped to
  `Limits.minCodeFontSize` (8) … `Limits.maxCodeFontSize` (36).
- **Rationale:** Supervisor charter step 13 (themes + Settings window): every change applies live, without reopening.
- **Acceptance:** (1) One change reaches the sessions of two windows. (2) An unchanged font is not re-applied.
  (3) `apply(fontName:size:)` changes the view's font and keeps the symbol cascade, whose `⎾ ⎿` entry is scaled to the
  new font's cell (TE-REN-02), followed by Menlo for the agent dingbats (FR-TERM-51). (4) An unknown name falls back.
  (5) Sizes outside the limits are clamped. (6) The cell width is the base font's `W` advance
  snapped to the device pixels of the view's window, never of the screen that had keyboard focus when the font was
  set, and it is measured again when the view moves to a window or screen of another scale (step 43 report 10).
- **Source:** `docs/slp/briefs/13-themes.md` Round B item 5; `CoreKit/TerminalSession.swift`.
- **Verification hint:** `TerminalLiveSettingsTests.swift::fontChangeReachesEveryOpenSessionOfEveryWindow`,
  `::unchangedFontIsNotReapplied`;
  `TerminalCellFittedFallbackTests.swift::cornersReachTheTopOfTheCellInsideItsWidth`;
  `AppearanceSettingsViewModelTests.swift::fontSizeIsClampedWhenSetAndWhenRead`.

### FR-TERM-17 · Rename a terminal tab
- **Statement:** The user shall be able to give a terminal tab a name: a double-click on its pill, the pill's context
  menu item "Rename Tab…" / "Đổi tên tab…", or File → "Rename Terminal Tab…" / "Đổi tên tab terminal…" (selected
  tab; no shortcut) shows an inline field in the pill, prefilled with the pill's current name and selected. Return
  commits, Escape cancels, and a click elsewhere (the field losing the keyboard) commits. An empty or blank name
  clears the custom name (back to the automatic title, FR-TERM-08). A custom name wins over the shell's title changes
  until cleared and survives a restart of the shell in that tab. It is a plain value on `TerminalTab.customName`.
- **Rationale:** Several shells in one project are told apart by purpose ("server", "logs"), not by folder (step 43
  B2).
- **Acceptance:** (1) A double-click on a pill shows the field with the whole name selected; it neither closes the
  tab nor starts a drag. (2) Return commits; Escape keeps the previous name; a focus loss commits. (3) An empty name
  clears the custom name. (4) OSC title changes do not change a custom name; the tooltip and VoiceOver still follow
  the session title. (5) The name survives Restart. (6) The termination prompt names the tab by its custom name.
- **Source:** `docs/slp/briefs/43-peer-1.md` (B2); `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel+Rename.swift`,
  `App/Views/Terminal/TabStrip/TerminalTabRenameField.swift`.
- **Verification hint:** `TerminalTabRenameTests.swift` (all); `TerminalTabRenameClickTests.swift` (real double-click
  through `NSWindow.sendEvent`, Return, Escape, focus loss); render `p-tabs-rename-<size>-<en|vi>-<light|dark>.png`.

### FR-TERM-18 · Restore terminal tabs per project
- **Statement:** When a project opens again (relaunch, or reopening a closed project), Kite shall show the terminal tabs
  it had when it was last closed: the same count and order, the same custom names (FR-TERM-17), each in the folder its
  shell was last in (inside or outside the project), and the same selected tab. Each is a **fresh** login shell in the
  resolved environment, started like a new tab; no command is run again. The output the tab had comes back above the
  new prompt as read-only text when "Restore terminal output" is on (FR-TERM-25). An AI-session
  tab (New AI Session) comes back as a plain shell in its folder with its name (and its output, FR-TERM-25); `claude`
  is never relaunched automatically. The tabs are stored per project in `terminal.openTabs` (versioned records; at most
  `Limits.maxRememberedTerminalTabProjects` projects) when a tab opens, closes, is renamed or is selected, and when
  the project closes or the app quits. The folder is the shell's own (libproc), read off the main actor
  within `Timing.terminalFolderReadTimeout` (250 ms) after each change and, for close and quit, while the shells still
  run; a read that fails or times out keeps the last known folder. At most `Limits.maxRestoredTerminalTabs` (12) tabs
  are restored (the first in strip order; a selection past them selects the first). A folder that no longer exists
  falls back to the project root (a `.debug` log without the path). Settings → General → "Restore terminal tabs"
  (`terminal.restoresTabs`, on by default) turns it off: then one tab opens in the root and the project's record is
  removed. A tab the user opens while the remembered folders are checked wins (nothing is restored).
- **Rationale:** Step 43 B4: several named shells per project (FR-TERM-17) should survive a relaunch the way editor
  tabs do (FR-EDIT-20), without re-running anything the user did not ask for.
- **Acceptance:** (1) Each change writes the record. (2) Reopening restores order, names, selection and folders, with
  fresh shells and no startup command. (3) A missing folder opens in the root. (4) The limit holds. (5) Toggle off: one
  tab, record removed. (6) An AI-session tab returns as a plain shell. (7) A failed or slow folder read keeps the last
  folder. (8) A panel without a memory (tests, renders) reads and writes nothing; a panel closed before its first
  tabs opened keeps the record.
- **Source:** `docs/slp/briefs/43-peer-3.md`; `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel+Restore.swift`,
  `TerminalTabsRecord`, `TerminalTabRecord`, `TerminalTabsMemory`, `TerminalShellFolderRead`,
  `LibprocForegroundProcessInspector+WorkingDirectory.swift`.
- **Verification hint:** `TerminalTabsRestoreTests.swift` (all); `RestoreTerminalTabsSettingsTests.swift` (all);
  `ShellWorkingDirectoryTests.swift` (all, a real shell that `cd`s); renders `p-restore-settings-*`,
  `p-restore-strip-*` (`TerminalTabsRestoreSnapshotTests`). A real relaunch: not live-checked. Output: FR-TERM-25.

### FR-TERM-19 · Shell integration (zsh)
- **Statement:** When Settings → General → "Shell integration (zsh)" (`terminal.shellIntegration`, on by default) is
  on and the login shell is zsh, a new terminal tab shall start zsh through Kite's wrapper folder
  `Application Support/<bundle id>/ShellIntegration/zsh` (written at launch in the environment-ready step, only when
  its content differs; folder 0700, files 0600), without editing any user file: `ZDOTDIR` points at the wrapper,
  `KITE_USER_ZDOTDIR` carries the user's own `ZDOTDIR` (absent when the user has none) and
  `KITE_SHELL_INTEGRATION_NONCE` a fresh 128-bit random hex nonce per session. Each wrapper file runs the user's file
  of the same name with the user's `ZDOTDIR` (a value the user's `.zshenv` sets is followed); at the end of startup
  the exported environment has the user's `ZDOTDIR` (or none) and no integration variable, `HISTFILE` is what zsh
  without Kite has, and `PS1`/`PROMPT`/`RPROMPT`, history variables and options are untouched. After the user's
  `.zshrc` the wrapper adds hooks that send OSC 133 `A` (prompt), `C` (command start), `D;<exit>` (only after a
  command ran; first precmd hook, so `$?` is the command's), each followed by the same OSC 633 mark (`C;<nonce>` and
  `D;<exit>;<nonce>`, signed with the session's nonce, fix round 2 N1), and OSC 633 `E;<escaped command>;<nonce>` with
  the command line as typed (VS Code escaping; none for a line starting with a space). The session reports
  `shellIntegrationStatus` (`.off` = turned off in Settings only, `.unavailable(error)` = on but this run's install
  failed, `.unsupportedShell(name)`, `.waiting`, `.active`) and calls `onShellCommand` once per finished command
  (text, start, end, exit status; once without status for a command still running when the shell ended); an `E`, `C`
  or `D` without the session's nonce is ignored, and a `D` counts only after the pending command's own `C` (a forged
  `D` while a command runs neither finishes it nor, on Kite's engine, paints a failure mark: with a nonce, Kite's
  screen takes a row's `C` / `D` only from the signed OSC 633 marks). Prompt rows with their command
  rows and exit status are kept per row, on the rows themselves. Other shells: no
  injection, status `.unsupportedShell`. An install failure is logged and kept (fix round 2, S2): the run has no
  integration, terminals still start with status `.unavailable`, and the error's readable message is shown in the
  Command History note and under the Settings → General "Shell integration" switch. `insert(text:)` types text at the
  cursor as a paste, never adding a newline.
- **Known limits (fix round 2):** the nonce stops a *replayed recording* (or a remote shell's own marks) from adding,
  starting or finishing commands; it is not secret from the user's own processes (`ps eww` reads the shell's start
  environment, and `set` prints the shell variable), so a local program in the session could sign marks (N2; history
  only pastes, never runs). The hooks are installed once, at the end of the wrapper's `.zshrc`: a plugin that later
  reassigns `precmd_functions` / `preexec_functions` (deferred loaders) drops them, and the status stays `.active`
  with no new commands (N11; LC1 checks oh-my-zsh / powerlevel10k). A user `unsetopt RCS` (in `.zshenv` or
  `.zprofile`) ends startup before the hooks: status stays `.waiting`, nothing leaks.
- **Rationale:** Step 49 (`docs/slp/reports/49-terminal-depth.md` D1, D2, §7.3): command history, command blocks and
  scrollback restore need to know where prompts and commands are; zsh first, correct before broad.
- **Acceptance:** (1) The user's four files run once each, in order. (2) Commands come back with exact text
  (multi-line included) and status; a line starting with a space never does. (3) No leak: a child zsh, `setopt`, the
  prompt and history variables and `env` match zsh without Kite in the same `HOME` (`ZDOTDIR` unset, from the
  environment, exported by the user's `.zshenv`); history lands in the user's `HISTFILE`. (4) A forged `E` (wrong
  nonce) is ignored. (5) Prompt rows survive reflow and the scrollback cap. (6) Off / not zsh: nothing
  injected. (7) Installer: four files, permissions, rewrite only on change, typed error.
- **Source:** `docs/slp/briefs/49-peer-1.md`; `Packages/TerminalKit/Sources/TerminalKit/Resources/ShellIntegration/zsh/`,
  `ShellIntegrationInstaller`, `ShellIntegrationLaunch`, `ShellIntegrationMonitor`, 
  `TerminalCore/Shell/`, `TerminalScreen+ShellIntegration.swift`; `App/Services/Terminal/ShellIntegrationPreparer.swift`.
- **Verification hint:** `ZshIntegrationHostedTests.swift` (real zsh, temp `HOME`); `ZshStartupCaseHostedTests.swift`
  (`unsetopt RCS` in `.zshenv` / `.zprofile`, `NO_GLOBAL_RCS`, a `.zshenv` that unsets `ZDOTDIR`, a nested `zsh -i`);
  `ForgedShellMarkTests.swift`, `ShellMarkSignatureTests` (N1); `ShellIntegrationEngineTests.swift`
  (synthetic streams); `ShellIntegrationDecoderTests`, `ShellCommandTrackerTests`, `ShellRowMarkTests`
  (TerminalCore); `ShellIntegrationEnvironmentTests`, `ShellIntegrationInstallerTests`;
  `AppTests/ShellIntegrationSettingsTests.swift`. Live check (LC1): Claude Code in a tab behaves as before.

### FR-TERM-20 · Command history store (per project)
- **Statement:** While Settings → General → "Remember terminal commands" (`terminal.commandHistory`, on by default,
  FR-SET-26) is on, every command a shell-integrated terminal tab reports (FR-TERM-19, any folder)
  shall be remembered in the history of the tab's project (its canonical root), shared by all its tabs and kept
  across relaunches: one JSON file per project in `Application Support/<bundle id>/CommandHistory/`, named by the
  SHA-256 (lowercase hex) of the canonical project path, which the file also holds and which is checked on read (a
  file with another path is not used). The file has a format version; an entry is `{command, lastRunAt,
  lastExitStatus?, runCount}`, newest first. The same exact text is one entry, moved to the top with `runCount` + 1
  and the new time and status. Text that starts with a space, is empty or blank, or is longer than 8 KiB (UTF-8) is
  not kept. At most 1,000 entries per project (the oldest go) and 200 project files (the least recently written
  go). Writes are debounced 1 s (`TerminalKitTiming.commandHistoryWriteDebounce`), atomic, folder 0700 and files
  0600, and flushed at quit and when the project closes. A file that cannot be read (damaged, newer format) is
  reported as an error and never overwritten until the user clears it. Turning the setting off stops recording and
  keeps what is saved (plan 49 §7.2); nothing asks. Command text is never logged.
- **Known limits (fix round 2):** a command run while zsh's history mechanism is off has an empty `$1` in `preexec`
  and is not recorded (N3). The project key is `standardizedFileURL`, which does not resolve symbolic links: the same
  project opened through a symlinked path has a history of its own (N4), as elsewhere for `Project.url`.
- **Rationale:** Step 49 (`docs/slp/reports/49-terminal-depth.md` D3, §7.2): the user's example — Kite remembers the
  commands run in each project. A file instead of `UserDefaults`: unbounded user data, one folder to delete.
- **Acceptance:** (1) Entries survive a new store instance (relaunch). (2) Duplicates collapse to the top with their
  count. (3) Leading space, blank and oversize text are dropped. (4) The 1,000-entry and 200-file caps hold. (5) A
  file holding another project's path is not used. (6) A damaged file throws and is not overwritten by later
  records. (7) Clear and remove work; permissions are 0700 / 0600. (8) Many records within the debounce are one
  write; flush writes at once. (9) Tabs of one project share its history; two projects are apart; setting off
  records nothing and keeps the entries.
- **Source:** `docs/slp/briefs/49-peer-2.md`; CoreKit `CommandHistoryStore`, `CommandHistoryEntry`,
  `CommandHistoryError`; TerminalKit `CommandHistory/` (`FileCommandHistoryStore`, `CommandHistoryList`,
  `CommandHistoryFile`, `CommandHistoryDisk`); `App/Services/Terminal/CommandHistoryRecorder.swift`,
  `App/Composition/AppEnvironment+CommandHistory.swift`.
- **Verification hint:** `Packages/TerminalKit/Tests/TerminalKitTests/CommandHistory/` (temp folder only);
  `AppTests/CommandHistoryRecordingTests.swift`.

### FR-TERM-21 · Command History popup
- **Statement:** File → "Command History…" (⇧⌘H in both presets; Search Everywhere → Actions; Keymap) shall show a
  palette card like Quick Open over the key project window, after showing the terminal panel when hidden (a maximized
  terminal stays maximized), on the terminal panel just under its tab strip, centred on it and at most its width
  less 16 pt a side (moved up when the panel is too short for three rows; Quick Open's place while the panel is not
  measured, UX2-06), listing the project's remembered commands newest first. A row shows the command on one
  line in the terminal font's family at the UI text size (tail-truncated; full text for VoiceOver, and in the tooltip
  only while the line is cut or the command has several lines, UX1-15), when it last ran, "exit N" in red with a
  failure mark (UX2-09) when non-zero and "×N" when it ran more than once. Typing filters:
  case-insensitive, every space-separated word must occur, the order stays. ↑/↓ move, ↩ puts the selected command
  at the active terminal tab's prompt as a paste (`insert(text:)`, never pressing Return) and focuses that tab (one
  is opened first when there is none), Esc or a click outside closes (a click outside also reaches what is under it,
  e.g. the terminal, UX1-05), ⌘⌫ forgets the selected command. Its own texts:
  no commands yet; no match; shell integration off (Settings); shell integration on but not set up in this run
  ("Command history needs shell integration, which could not be set up: <error>", fix round 2 S2); "Command history
  needs zsh; your shell: <name>";
  waiting for the first prompt; recording off (the list stays, with the note); an unreadable history (its message
  and Clear History…). Footer: "Start a command with a space to keep it out of history." and "Clear History…" (only
  with commands to clear and no error, whose message offers it already; UX2-07, UX2-08).
  "Clear Command History…" (the footer, the error state, and the File menu near the terminal items, enabled with a
  key project window) asks first in a confirmation dialog with a destructive button; only then is the project's
  history deleted. A failed remove or clear shows an alert. English and Vietnamese ("Lịch sử lệnh").
- **Rationale:** Step 49 D3: find a past command and put it back at the prompt without running it. ⇧⌘H is free in
  both presets; ⌃R stays the shell's own search.
- **Acceptance:** (1) Order and filter words. (2) ↩ inserts the exact text without a newline into the active tab and
  focuses it; a tab is opened when none exists. (3) Esc closes; ⌘⌫ removes. (4) Every state above has its text.
  (5) Clear asks first and clears only on confirmation. (6) The key passes the conflict tests in both presets, shows
  in Keymap, and Search Everywhere finds the item ("history", "command").
- **Source:** `docs/slp/briefs/49-peer-2.md`; `App/ViewModels/Terminal/CommandHistoryViewModel.swift`,
  `WorkspaceViewModel+CommandHistory.swift`, `App/Views/Terminal/CommandHistory/CommandHistory*.swift`, `App/Commands/TerminalCommands.swift`,
  `ShortcutRegistry` (`showCommandHistory`).
- **Verification hint:** `ListRowTooltipTests.swift::aCommandHistoryRowShowsTheCommandWhenCutOrOnSeveralLines`;
  `AppTests/CommandHistoryViewModelTests.swift`, `CommandHistoryStateTests.swift`,
  `CommandHistoryShortcutTests.swift`, `KeymapPresetTableTests.swift`; renders `CommandHistorySnapshotTests`
  (`p2-history-*`). Live check: ⇧⌘H in a zsh tab after a few commands.

### FR-TERM-22 · Jump to the previous / next prompt
- **Statement:** View → "Previous Prompt" (⌘↑) and "Next Prompt" (⌘↓), in both presets, shall
  scroll the focused terminal so the prompt the shell marked (OSC 133 `A`, FR-TERM-19) above / below the view's top
  row becomes its top row; next is clamped at the live bottom; repeated presses walk on; nothing moves at the first /
  last prompt. The keys act only while a terminal view has keyboard focus (`ShortcutContext.terminal`) and are then
  never sent to the running program; with the editor or the tree focused the items are disabled and ⌘↑ / ⌘↓ keep their
  meaning there. Without prompt marks the items stay enabled for a focused terminal (so the keys still never reach the
  program) and do nothing; their help tag says "Needs shell integration (zsh)". Nothing is sent to the shell.
  Search Everywhere → Actions and Settings → Keymap list both. On the alternate screen nothing moves.
- **Rationale:** Step 49 D4, plan §7.4: move through long output by command, not by page.
- **Acceptance:** (1) Previous walks every prompt above the top row up to the first, next every prompt below it down
  to the live bottom (clamped). (2) The same after a reflowing resize and after the scrollback cap
  trimmed old prompts. (3) No byte reaches the PTY. (4) Both presets bind ⌘↑ / ⌘↓ in the `.terminal` context, which
  overlaps only `.global` and itself; no conflict; Keymap rows in English and Vietnamese. (5) The items are disabled
  without a focused terminal.
- **Source:** `docs/slp/reports/49-terminal-depth.md` D4 and §7.4; `docs/slp/briefs/49-peer-4.md`;
  `TerminalCommandBlocks`, `TerminalGridView+CommandBlocks`,
  `App/Commands/TerminalBlockCommands.swift`, `TerminalTabsViewModel+CommandBlocks`, `ShortcutRegistry`.
- **Verification hint:** `TerminalCoreTests/Shell/TerminalCommandBlocksTests.swift` (jump targets);
  `TerminalKitTests/ShellIntegration/KiteCommandBlockTests.swift`
  (`previousPromptWalksUpToTheFirstPrompt`, `nextPromptWalksDownAndStopsAtTheLiveBottom`, `noneOfItWritesToTheShell`);
  `TerminalMenuKeyEquivalentTests.swift`, `AppTests/GridTerminalKeymapDeclineTests.swift` (the views decline the keys);
  `AppTests/TerminalBlockShortcutTests.swift`, `TerminalCommandBlockTests.swift`
  (`availabilityFollowsEveryStatusAndTheFocusedTab`), `KeymapPresetTableTests.swift`;
  `AppTests/KeymapMenuLiveTests+TerminalBlocks.swift` (fix round 2 S4: the real menu takes ⌘↑ ⌘↓ ⌘K over the terminal view, no byte to the PTY; with no terminal focused it leaves ⌘↑ / ⌘↓ to a text view).

### FR-TERM-39 · Scrollback keys: page, top, live
- **Statement:** View → "Scroll Page Up" / "Scroll Page Down" (⌘PgUp / ⌘PgDn) and "Scroll to Top" /
  "Scroll to Bottom" (⌘Home / ⌘End), in both presets and in the `.terminal` context, shall move the focused terminal's view: a page
  is one screen less one line (`TerminalKitLimits.scrollbackPageOverlapLines`, at least one line), so the line last
  seen stays in view; top shows the oldest line; end returns to the live bottom. Moves clamp at both ends. The keys
  are never sent to the running program and nothing is written to the shell. On the alternate screen (vim, less, a
  full-screen TUI) the items are disabled ("A full-screen program has no scrollback") and nothing moves; with no
  terminal focused they are disabled ("Click in a terminal first"). A view paged up stays put while output arrives.
  Search Everywhere → Actions and Settings → Keymap list all four.
- **Rationale:** Moving through long agent output by page without the mouse, beside the prompt jumps (FR-TERM-22).
- **Acceptance:** (1) Page up / down move by rows − 1 lines and clamp at the top and the live bottom.
  (2) Top and end reach the oldest line and the live bottom. (3) On the alternate screen nothing moves and no byte
  reaches the PTY. (4) Both presets bind the keys in `.terminal`, no conflict; Keymap rows in English and Vietnamese.
  (5) The items are disabled without a focused terminal or on the alternate screen.
- **Source:** `docs/slp/reports/KX-03-scrollback-keys.md`; `TerminalViewport+Move`,
  `TerminalGridView+ScrollbackKeys`, `ShortcutRegistry+Scrollback`,
  `TerminalTabsViewModel+ScrollbackKeys`, `TerminalBlockCommands`.
- **Verification hint:** `TerminalKitTests` `ScrollbackKeysEngineTests`, `TerminalViewportMoveTests`;
  `AppTests/TerminalScrollbackShortcutTests.swift`, `TerminalScrollbackCommandTests.swift`,
  `TerminalScrollbackHostedTests.swift`, `KeymapMenuLiveTests+TerminalBlocks.swift`.

### FR-TERM-23 · Output of the last command
- **Statement:** Edit → "Select Output of Last Command" and "Copy Output of Last Command" (no key), and the same two
  items in the terminal's context menu (after Copy and Paste), shall select / copy the output of the
  last finished command of the focused (context menu: the clicked) terminal: its rows from the `C` mark up to, not
  including, the `D` row where the next prompt starts, soft-wrapped rows joined, trailing blanks of each line and
  trailing blank lines dropped (the Copy rules, TE-IN-10). A command still running is not "last": the one before it
  is. Select scrolls the rows into view when they are not all shown. Without prompt marks (or without a finished
  command whose rows are still in the scrollback) the items are disabled (Edit: help tag "Needs shell integration
  (zsh)"). Copy writes plain text only and never empties the pasteboard for a command that printed nothing. Text is
  never logged; nothing is sent to the shell.
- **Rationale:** Step 49 D4: hand a command's output to Claude Code or a bug report without dragging over it.
- **Acceptance:** (1) Exact text for multi-line, wrapped and empty output and with a running command.
  (2) The selection covers the output rows. (3) Context menu: the items target the clicked view and are enabled only
  with an output. (4) English and Vietnamese titles.
- **Known limits:** the last line of output that ends without a newline (`printf foo`) is on the `D` row and is not
  part of the output (it also shares its row with the next prompt, FR-TERM-19).
- **Source:** as FR-TERM-22; `TerminalContextMenu`, `WorkspaceViewModel+TerminalOutput`.
- **Verification hint:** `TerminalCommandBlocksScreenTests.swift` (text, selection); `KiteCommandBlockTests.swift`;
  `TerminalContextMenuTests.swift`; `AppTests/TerminalCommandBlockTests.swift::copyLastOutputWritesTheFocusedOutputOnly`.

### FR-TERM-24 · Failed-command mark
- **Statement:** The prompt row of a command whose exit status is not 0 (130 for ⌃C included) shall
  carry a red bar (`NSColor.systemRed`, which follows light, dark and Increase Contrast) in the padding left of the
  terminal's first column (bar width, inset and gutter in `TerminalFailureMarkLayout`), never over text, with the
  tooltip "Exit status N" (English and Vietnamese). The marks follow scrolling, resizing (reflow) and new output, and
  disappear with prompts trimmed from the scrollback and with Clear Terminal. Only sessions with shell integration
  read prompt records for them; none on the alternate screen. On Kite's engine a mark update reads only the prompts
  of the rows in view from the screen's scrollback mark index (kept as lines enter and leave the scrollback; rebuilt
  only on a reflow), never a snapshot or a walk over the scrollback (fix round 2, S1): within the 50 ms main-thread
  budget at 100,000 scrollback lines. A `D` without its prompt's own signed `C` paints no mark (N1).
- **Rationale:** Step 49 D4: see failures at a glance in a long scrollback.
- **Acceptance:** (1) Exit 1 and 130 marked, 0 not. (2) The marks sit on the right view rows after scrolling and
  after a reflowing resize. (3) Trimmed prompts lose their mark. (4) Renders in light and dark.
- **Source:** as FR-TERM-22; `TerminalFailureMarkView`, `TerminalFailureMarkLayout`.
- **Verification hint:** `TerminalCommandBlocksTests.swift::failedPromptsAreTheNonZeroOnes`,
  `TerminalCommandBlocksScreenTests.swift::failedPromptsAreTheNonZeroExitsAndSurviveReflow`,
  `::trimmedPromptsLoseTheirFailureMarks`; `KiteCommandBlockTests.swift::failureMarksShowTheFailedPromptsInView`,
  `::failureMarksSurviveAReflowingResize`;
  `KiteFailureMarkCostTests.swift`, `TerminalCoreTests/Shell/ShellPromptIndexTests.swift` (S1);
  `ForgedShellMarkTests.swift` (N1). Render: `p4-failure-*` (`TerminalFailureMarkSnapshotTests`). The tooltip outside
  the view's superview bounds (N8) is an LC1 live step. The marks leave the view unclipped; the render harness
  clips it again for the window's pass, guarded by `TerminalStripCaptureTests.swift::stripSurvivesTheCapture` (fix
  round 3: the tab strip stays in renders).

### FR-TERM-25 · Restore terminal output
- **Statement:** While Settings → General → "Restore terminal tabs" (FR-TERM-18) and "Restore terminal output"
  (`terminal.restoresScrollback`, on by default; shown disabled and off while Restore terminal tabs is off, the stored
  choice kept, UX2-38) are both on, Kite
  shall save each running tab's output when the project closes or the app quits (the moments FR-TERM-18 writes, while
  the shells still run), and a tab restored from that record shall show it again, read-only, above its new shell's
  first prompt, followed by one dim line "Restored <date, time>" (localized; the date and time the output was **saved**,
  read from the file's header line `kite-scrollback 1 <seconds>`, which the importer strips; step 49 fix round 1). The
  output is the **normal buffer** only (scrollback and screen; never the alternate screen of a full-screen program) as
  **plain text** (no escape sequences), soft-wrapped rows joined into logical lines, blank lines at the end dropped,
  the newest lines kept within `Limits.maxRestoredScrollbackLines` (2,000) and `Limits.maxRestoredScrollbackBytes`
  (256 KiB of UTF-8). It is stored in `Application Support/<bundle id>/Scrollback/<uuid>.txt` (folder 0700, file
  0600; a file without a well-formed header is refused and deleted) and the tab's record (`TerminalTabRecord.scrollbackID`, record version 2; version 1 records still restore,
  without output) holds the id. Before it is shown, every control character but `\n` is removed (C0 with ESC and CR,
  DEL, C1) and `\n` becomes `\r\n`, so nothing in the file can run OSC 52, set a title, make a link, ring the bell,
  count as user input or as a shell-integration mark. A file is deleted when it is read, when the user closes its
  tab, when its record is dropped (project cap, Restore terminal tabs off), and at launch when no record points to it
  (once per run, after the records loaded). Turning Restore terminal output off stops saving and deletes nothing
  (Supervisor decision 2026-11-11 §7.2): output saved before still comes back once, at the next restore, and the
  switch's hint says so (fix round 2, N6). The saved output is read (and its file deleted) only once the restore goes
  ahead: when the user opens a tab while the remembered folders are checked, no file is read (N10). The text is fed
  without stalling the main thread past 50 ms: the engine parses it in bounded lock holds (N5). An AI-session tab's output comes back like any other, in a plain shell.
  Saving or reading failures are logged (typed `TerminalScrollbackError`); the tab then comes back without output.
- **Rationale:** Step 49 (`docs/slp/reports/49-terminal-depth.md` D5, §7.2): a relaunch should not lose what the tabs
  showed; plain text because replaying sequences could re-run clipboard writes, titles or links.
- **Acceptance:** (1) The engine exports joined, trimmed, limited plain text without the alternate screen; wide
  characters intact. (2) Fed text is sanitized: no bell, title, clipboard, link, user input or mark; the separator is
  dim and localized (EN/VI). (3) Store: round trip, read once, 0700/0600, orphans once per run, foreign files
  untouched, a file over the limit, not UTF-8 or without the header refused; each save keeps its own time (fixed
  clock) and the separator shows it, not the restore time. (4) Close/quit saves while both switches are on; restore
  gives the text to the new session and deletes the file; a restart does not show it again. (5) Tab closed or record
  dropped by the cap: its file is deleted. (6) Output off: nothing saved, nothing deleted; Restore terminal tabs off:
  nothing saved. (7) Version 1 records decode.
- **Source:** `docs/slp/briefs/49-peer-5.md`; CoreKit `TerminalSession.scrollbackText`,
  `TerminalConfiguration.restoredScrollback`, `TerminalScrollbackStoring`, `TerminalScrollbackError`; TerminalCore
  `Restore/` (`TerminalPlainTextExport`, `TerminalScreen+PlainText`, `TerminalRestoredText`); TerminalKit `Restore/`
  (`TerminalScrollbackStore`, `TerminalRestoredScrollback`, `TerminalRestoreStrings`),
  `KiteTerminalSession+Scrollback.swift`; App
  `TerminalTabsViewModel+Scrollback.swift`, `AppEnvironment+TerminalScrollback.swift`.
- **Verification hint:** TerminalCore `Restore/` tests (`TerminalPlainTextExportTests`, `TerminalScreenPlainTextTests`,
  `TerminalRestoredTextTests`); TerminalKit `Restore/` tests (`ScrollbackExportEngineTests`,
  `ScrollbackRestoreSessionTests` with a real `sh` in a temp `HOME`, `TerminalScrollbackStoreTests`,
  `TerminalRestoreStringsTests`); `AppTests/TerminalScrollbackRestoreTests.swift`,
  `AppTests/RestoreTerminalOutputSettingsTests.swift`; renders `p5-restored-tab-*`, `p5-output-settings-*`
  (`TerminalScrollbackRestoreSnapshotTests`). A real
  relaunch: not live-checked. Fix round 2: `RestoredScrollbackFeedTimingTests` (N5),
  `AppTests/TerminalScrollbackRestoreRaceTests.swift` (N10).
- **Known limits (fix round 2):** the tab record is version 2; a downgrade to 1.0.0 (which reads version 1 only)
  restores no tabs and leaves the `Scrollback/*.txt` files (1.0.0 has no orphan cleanup) (N7).

### FR-TERM-26 · Clickable `path:line:col` in terminal output
- **Statement:** A ⌘-click on printed text of the form `path:line` or `path:line:col`
  (compiler, linter, grep and test-runner output) shall open that file in Kite's editor at that line and column when
  the file is inside the session's project, reveal it in Finder when it is outside, and do nothing when no such
  regular file exists. A path is relative (`a/b.c`, `./x`, `../x`) or absolute, has no whitespace, and has a `/` or an
  extension with a letter; line and column are positive ASCII decimals that fit an `Int`; one trailing `:` (as in
  `a.c:3:5:`) and trailing `.`, `,`, `;`, `!`, `?`, `)`, `]`, `}` are not part of it, and a leading `(`, `[` or `{`
  the path does not close is dropped. A relative path is tried in the shell's current folder (the OSC 7
  folder, else the shell process's folder), then in the project root.
  The file system is checked off the main actor, on the click only. OSC 8 links and `http`/`https`/`file` URLs win
  over a path on the same cells, and text inside a URL is never a path. A ⌘-clicked `file://`
  link (OSC 8) goes to the editor inside the project and to Finder outside; it is never launched. `http(s)` links
  open as URLs. Not handled: `path(line,col)` (MSBuild/tsc style), paths
  with spaces, bare paths without a line (added by FR-TERM-55), `~/`. A folder path opens in Finder (FR-TERM-107).
- **Rationale:** Step 49 D6: Claude Code, compilers and test runners print `file:line:col`; jumping to it from the
  terminal is the main reason to keep Kite's editor next to the terminal.
- **Acceptance:** (1) The detector finds the forms above and rejects zero or too large numbers, `C:\x`, `host:port`,
  `scheme://…` and paths inside URLs; wide characters before a match and soft-wrapped lines map to the right cells;
  its work is linear in the line. (2) Resolution: relative to the shell folder, then the project root; absolute inside
  → editor, outside → Finder; a symlink out of the project → Finder; missing file or a folder → nothing (a `.debug`
  log without the path). (3) ⌘-hover underlines the candidate (no file system check) with the
  `path:line[:col]` tooltip; ⌘-click opens it; a plain click does nothing. (4) ⌘-click on a path
  opens it (no selection, no mouse report); a plain click or a drag off the cell does nothing; an OSC 8 cell is not a
  path. (5) A `file://` link goes to
  the editor (inside) or Finder (outside); another host is ignored. (6) The editor receives `open(url:line:column:)`
  with the printed column (1 when none).
- **Source:** `docs/slp/reports/49-terminal-depth.md` D6; `docs/slp/briefs/49-peer-3.md`;
  `TerminalPathLocationDetector`, `TerminalPathLocation`, `TerminalLinkHit`, `TerminalPathLocationResolver`,
  `TerminalLinkDispatch`, `TerminalGridView+LinkClick`,
  `App/Composition/AppEnvironment.swift`.
- **Verification hint:** `PathLocationDetectorTests.swift` (all), `LinkHitTests.swift::pathLocationIsATarget`,
  `::osc8AndURLsWinOverAPath` (1); `PathLocationResolverTests.swift` (all) (2); `GridPathLinkTests.swift` (all) (3);
  `GridFileLinkTests.swift` (all) (5);
  `TerminalEditorLinkRouterTests.swift::pathLocationColumnReachesTheEditor`, `::lineAndColumnOpenAtThatPosition` (6).
  Not checked live.

### FR-TERM-27 · Clear Terminal
- **Statement:** Edit → "Clear Terminal" (⌘K in both presets, `.terminal` context) shall clear the focused terminal's
  scrollback and screen, as Terminal.app does: the current prompt line (the idle prompt's first row,
  else the cursor's row) moves to the top with the cursor, everything above it and the scrollback are dropped with
  their prompt marks (FR-TERM-22/24), the view returns to the live bottom. The shell is sent nothing (no `clear`, no
  ⌃L); the screen is changed by the host directly, never by feeding sequences. On the alternate screen (vim, less, a
  full-screen TUI) only the normal screen's scrollback is dropped. The item is enabled while a terminal has focus
  (with or without shell integration); the key is then never sent to the program.
- **Rationale:** Step 49 D7: the most used terminal action missing so far.
- **Acceptance:** (1) After ⌘K: no scrollback, the prompt line is the top row, the cursor on it, the rows below
  blank, no prompt mark above it. (2) A running command keeps the cursor's row. (3) The alternate screen is kept.
  (4) No byte reaches the PTY. (5) Conflict-free in both presets; Keymap rows.
- **Source:** `docs/slp/reports/49-terminal-depth.md` D7; `TerminalScreen+ClearTerminal`,
  `TerminalEngine+CommandBlocks`, `TerminalBlockCommands`.
- **Verification hint:** `TerminalCommandBlocksScreenTests.swift::clearKeepsThePromptLineAtTheTopAndDropsTheMarksAbove`,
  `::clearWhileACommandRunsKeepsTheCursorLine`, `::clearOnTheAlternateScreenOnlyDropsTheScrollback`;
  `KiteCommandBlockTests.swift`
  (`clearKeepsThePromptLineAndDropsTheMarksAbove`); `AppTests/TerminalBlockShortcutTests.swift`.

### FR-TERM-28 · Shift-Return inserts a new line
- **Statement:** With Settings → Shell → Behavior → "Shift-Return inserts a new line" on
  (`terminal.shiftReturnSendsNewline`, on by default), Shift-Return (the main Return key with Shift as the only one of Shift, Control, Option and Command;
  Caps Lock does not count) in a terminal tab sends ESC CR (`1B 0D`), which Claude Code reads as "new line in the
  prompt". While Codex has the tab's foreground (the pills' agent rule, `TerminalForegroundActivity.agent`, read at
  the key) it sends ⌃J (`0A`) instead, Codex's own new-line key (CODEXNL, ADR 2026-12-02). Return, keypad Enter and
  Return with Control or Option are unchanged. While an input method composes,
  Shift-Return belongs to the composition and ESC CR is not sent. With the switch off, Shift-Return sends what the
  engine sends by itself: a plain CR (the engine keeps the kitty keyboard protocol off, FR-TERM-33). With
  the switch on, ESC CR is sent.
  The engine reads the switch at each key, so a change applies to open tabs at once. The hint names Claude
  Code-style multi-line prompts.
- **Rationale:** Step 50 C3 and Supervisor decision 2026-11-14 (3): multi-line prompts in Claude Code out of the box,
  without `/terminal-setup`; a shell reads ESC CR as Meta-Return, usually harmless.
- **Acceptance:** (1) On: ESC CR; ⌃J while Codex has
  the foreground, ESC CR for Claude Code and a plain shell (CODEXNL). (2) Off: the
  engine's own bytes (recorded per mode). (3) Return unchanged; Option / Control / keypad Enter are not the
  new line key. (4) While composing, no ESC CR. (5) A switch change reaches an open tab at the next key.
- **Source:** `docs/slp/briefs/50-peer-1.md`; `Packages/TerminalKit/Sources/TerminalKit/Input/TerminalShiftReturn.swift`,
  `TerminalInputBehavior.swift`, `TerminalGridView+KeyInput.swift`; `App/Settings/TerminalInputBehavior+Settings.swift`.
- **Verification hint:** `GridShiftReturnTests.swift` (all, real `keyDown`); `GridShiftReturnCodexTests.swift` (Codex); `TerminalBehaviorSettingsTests.swift`; render `s50-terminal-behavior-*`. Live: LC1 steps 1 and 2
  (`docs/slp/reports/50-terminal-comfort.md` §9); Codex 0.160.0 measured in a pty (ADR 2026-12-02).

### FR-TERM-29 · New tabs open in the current tab's folder
- **Statement:** Settings → Shell → Behavior → "New tabs open in" (`terminal.newTabFolder`): "Project folder" (the
  default) or "Current tab's folder". With the latter, ⌘T, the "+" button and the empty state's New Terminal start the
  new shell in the selected tab's current folder: the shell's own (libproc), read off the main actor
  within `Timing.terminalFolderReadTimeout`. The new tab opens in the project root when there is no selected tab, its
  shell has ended, or the folder is unreadable, too slow or no longer a folder. Any existing folder is used, also one
  outside the project. Open Terminal Here (FR-TREE-21) and New AI Session keep their own folders. Read at each new tab.
  Folder paths are never logged.
- **Rationale:** Step 50 C1: a new tab where you are working.
- **Acceptance:** (1) Project folder: the root, the selected shell is not asked. (2) Current: the selected tab's
  folder, inside or outside the project, the selected tab and not the first. (3) Fallback to the root for: unknown
  folder, a folder that no longer exists, a slow read, an exited tab, no selected tab. (4) Open Terminal Here keeps its
  folder. (5) A panel closed while the folder is read opens no tab.
- **Source:** `docs/slp/briefs/50-peer-1.md`; `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel+NewTabFolder.swift`,
  `App/Services/Terminal/TerminalNewTabPlacement.swift`, `TerminalShellFolderRead`.
- **Verification hint:** `TerminalNewTabFolderTests.swift` (all; the folder read is faked through the session
  protocol, `FakeTerminalSession.shellWorkingDirectoryResult`); `ShellWorkingDirectoryTests.swift` (the libproc read,
  a real shell); render `s50-terminal-behavior-*`. Live: LC1 step 3.

### FR-TERM-30 · Copy on select
- **Statement:** With Settings → Shell → Behavior → "Copy on select" on (`terminal.copiesOnSelect`, off by default),
  finishing a mouse selection in a terminal (the release after a drag, a double or triple click, a Shift-click that
  extends the selection) with a non-empty selection copies it to the general pasteboard, exactly what Copy (⌘C)
  copies: plain text only. A plain click (which clears the selection), keyboard Select All and a mouse press reported
  to a program copy nothing. The engine reads the switch at each selection, so a change applies to open tabs at once.
  Copied text is never logged.
- **Rationale:** Step 50 C5: one step fewer for people used to it.
- **Acceptance:** (1) On: drag, double and triple click copy Copy's text (Shift-click too). (2) A plain click does not copy. (3) Off: nothing is copied. (4) Select All does not copy, on or off.
  (5) A switch change reaches an open tab.
- **Source:** `docs/slp/briefs/50-peer-1.md`; `TerminalGridView+Mouse.swift`.
- **Verification hint:** `GridCopyOnSelectTests.swift` (all, private pasteboard); `TerminalBehaviorSettingsTests.swift`; render `s50-terminal-behavior-*`. Live: LC1 step 4.
### FR-TERM-31 · Cursor shape and blink
- **Statement:** Every terminal tab shall show a cursor at the prompt: a fresh tab that has the
  keyboard focus in the key window draws it solid after the shell's first prompt. Settings → Terminal → Cursor
  chooses its shape (`terminal.cursorShape`: Block (default), Bar, Underline) and whether it blinks
  (`terminal.cursorBlinks`, on by default); a change applies at once to every open tab of every window and to new
  tabs. A program's own style (DECSCUSR `CSI 1–6 SP q`) wins until the program sends DECSCUSR 0 or a full reset (RIS),
  which return to the setting. Reduce Motion stops every blink (the setting's and a program's) and is followed live.
  The engine blinks with `TerminalKitTiming.cursorBlinkInterval`. The Settings preview ends at a prompt with the chosen shape.
- **Rationale:** Step 50 W3 (L2): users pick the cursor they are used to, and Claude Code's input line shows a clear
  caret.
- **Acceptance:** (1) A real shell's first prompt shows a solid cursor in a focused tab. (2) Each shape
  and blink setting is drawn. (3) A Settings change reaches open tabs; new tabs start with it. (4) A
  program's DECSCUSR stays over a setting change; DECSCUSR 0 and RIS return to the setting (also when split over two
  reads). (5) Reduce Motion: no blink, for the setting and for a program's blinking style. (6) Settings rows and
  preview in EN and VI.
- **Source:** `docs/slp/briefs/50-peer-2.md`; `TerminalCursorSetting`, `TerminalCursorShape` (CoreKit),
  `TerminalCursorStyleMapping`,
  `TerminalEngine.setDefaultCursorStyle`, `App/Views/Settings/TerminalCursorSettingsSection.swift`,
  `TerminalPreviewCursor.swift`, `TerminalAppearanceSync.swift`.
- **Verification hint:** `TerminalPromptCursorTests.swift` (1, real shells); `KiteCursorTests.swift`,
  `TerminalCursorStyleMappingTests.swift` (2–5);
  `AppTests/TerminalCursorSettingsTests.swift` (3); renders `cursor-kite-<shape>-*`,
  `cursor-settings-terminal-*` (`TerminalCursorSnapshotTests`, 6). Live: LC1 step 5.

### FR-TERM-32 · Hollow cursor without focus
- **Statement:** While a terminal view is not its window's first responder (focus in the file tree, the editor, a
  field) or its window is not key (another window or app in front), its cursor shall be drawn as an outline of the
  cell in every shape setting and shall not blink; it turns solid (and blinks again, if it blinks) as soon as the view
  has the keys again. The engine tracks it with `TerminalCursorBlink.isFocused`.
- **Rationale:** Step 50 W3 (L3): you see at a glance where typing goes.
- **Acceptance:** (1) Another first responder: hollow, steady; back: solid. (2) Window not key: hollow, steady; key
  again: solid. Each for Block, Bar and Underline.
- **Source:** `docs/slp/briefs/50-peer-2.md`; `TerminalCursorBlink.swift`, `TerminalGridView+Focus.swift`,
  `TerminalGridRenderer+Cursor.swift`.
- **Verification hint:** `KiteCursorTests.swift`:
  `anotherFirstResponderMakesItHollowAndSteady`, `aWindowThatIsNotKeyMakesItHollowAndSteady`;
  `KiteCursorTests.theHollowCursorIsAnOutline`; renders `cursor-kite-hollow-*`. Live: LC1 step 5.

### FR-TERM-33 · The kitty keyboard protocol is not supported
- **Statement:** Kite's terminal engine shall not support the kitty keyboard protocol: push `CSI > n u`, pop
  `CSI < n u`, set `CSI = n ; m u` and query `CSI ? u` change no state and the query gets no `CSI ? flags u` reply (a
  program's DA1-based check finds no support), also when split over chunks. Keys keep their legacy bytes: ⌃C is 0x03,
  so the pty's line discipline raises SIGINT for a cooked-mode child; Shift-Return is FR-TERM-28's ESC CR (switch on)
  or CR (off), before a push, after it and after the pop. While an input method composes, Kite sends no ESC CR.
- **Rationale:** Step 50 A1 and Supervisor decision x1a2 (kitty flags risk): ⌃C must always interrupt and Shift-Return
  must stay a key the program reads.
- **Acceptance:** (1) `CSI ? u` gets no reply. (2) Shift-Return after a push: ESC CR on, CR off, in the real tab too, and no ESC CR
  while composing.
- **Source:** `docs/slp/briefs/50-peer-x1a.md`, `50-peer-x1a2.md`; `TerminalGridView+KeyInput.swift`,
  `TerminalInputBehavior.swift`.
- **Verification hint:** `Session/KiteSessionKittyQueryTests.swift` (1), `Input/GridShiftReturnKittyTests.swift` (2),
  `AppTests/TerminalShiftReturnTabTests.swift` (2). Live: LC1 A-2 (Codex and Claude Code in a renamed copy).

### FR-TERM-34 · Agent keys reach the program
- **Statement:** No main-menu key without ⌘ shall act while a terminal view has keyboard focus, except ⌃Tab, ⌃⇧Tab,
  ⌃` (Kite classic Terminal), ⌃⇧` (Branches…) and ⌥F12 (JetBrains Terminal). The bindings that did
  (JetBrains ⌃⇧= / ⌃⇧- / ⌃⇧0 View > Bigger / Smaller / Actual Size, ⌃G Select Next Occurrence, ⌥⇧↑ / ⌥⇧↓ Move Line
  Up / Down) are `.globalExceptTerminal`: with a terminal focused their items have no key equivalent (the items stay;
  zoom stays clickable), elsewhere they keep it; their ⌘ keys (Kite classic ⌘+ / ⌘- / ⌘0) are not affected. So ⌃_
  (⌃⇧-, Claude Code's undo) reaches the program. The keys Claude Code and Codex read (Esc, ⌃C, ⌃V, ⌃_, ⌃G, ⌃O, ⌃R,
  ⌃T, ⌃J, ⌥↩, ⌥← / ⌥→, ⌥⌫, ⇧Tab) reach the program with the bytes of the parity table, also with the
  find bar open, in the project window's tab and with the terminal maximized. ⌥← / ⌥→ send ESC b / ESC f as in
  Terminal.app (FR-TERM-34a, FIXBASICS 2026-12-09; before, the xterm form CSI 1;3D / CSI 1;3C).
- **Rationale:** Step 50 A7: a main-menu key equivalent is offered to the menu before the terminal's `keyDown`.
- **Acceptance:** (1) Both presets: every `.global` binding without ⌘ is on the allowlist. (2) The former offenders
  keep their keys outside a focused terminal, lose them (no ⌘) inside it, and pass the conflict tests. (3) Each agent
  key sends the table's bytes in a window, with the find bar open and maximized; no view takes it as a
  key equivalent.
- **Source:** `docs/slp/briefs/50-peer-x1a.md`; `App/Shortcuts/ShortcutContext.swift`, `ShortcutRegistry.swift`,
  `Keymap.swift` (`menuShortcut(for:terminalFocused:)`), `App/Commands/ViewCommands.swift`,
  `EditorLineCommands.swift`.
- **Verification hint:** `AppTests/TerminalControlKeyAuditTests.swift` (1, 2), `AppTests/TerminalAgentKeyParityTests.swift`
  (3, real key-downs from the keyboard layout); report `docs/slp/reports/50-peer-x1a2.md` (bytes per key). Live:
  LC1 (⌃_ in Claude Code with the JetBrains preset).


### FR-TERM-34a · The Mac's line-editing keys
- **Statement:** In a terminal, ⌥← and ⌥→ shall send ESC b and ESC f (word left / right), ⌥⌫ ESC DEL (delete the
  word before the cursor), ⌘← and ⌘→ ⌃A and ⌃E (line start / end) and ⌘⌫ ⌃U (delete to the line start), whatever
  the cursor mode and the Option as Meta setting, as Terminal.app (and, for ⌘⌫, iTerm2) send them. Other modifier
  combinations keep their xterm encoding; other ⌘ keys still never reach the program.
- **Rationale:** FIXBASICS (BASICS2 bug 4): ⌥← printed ";3D" at a zsh prompt and ⌘← did nothing.
- **Acceptance:** `MacEditingKeysTests` (all); `GridMenuKeyEquivalentTests.commandArrowsSendTheLineStartAndEnd`;
  `TerminalAgentKeyParityTests` (⌥← ⌥→ in the four places), `GridTerminalKeymapDeclineTests` and
  `DeleteLineKeyRoutingTests.terminalViewDeclinesCommandDelete` (⌘⌫, a preset key, is declined as a key equivalent and
  sends ⌃U only); hosted rows T18 (`fixbasics/a03-keys`).
- **Source:** `Packages/TerminalKit/Sources/TerminalCore/Input/MacEditingKeys.swift`.
### FR-TERM-35 · A resize gives the program a few window sizes, ending with the right one
- **Statement:** While the shell runs, a session shall change its PTY window size (`TIOCSWINSZ`, so SIGWINCH) at
  most once per `TerminalKitTiming.resizeCoalesceInterval` (80 ms). The first grid change after a
  quiet interval is sent at once; later changes within the interval are folded into one trailing send, which always
  carries the last grid; a grid equal to the one sent is not sent again. The screen itself reflows at once; only the
  program's window size waits. The spawn's size and a zoom step (View > Bigger / Smaller) are sent at once. A session
  that exits or closes drops a pending send. The engine sends no pixel size.
- **Rationale:** Step 50 A4: a live window resize, a sidebar toggle or a maximize animation changed the grid once per
  frame, and Ink (Claude Code) and ratatui (Codex) redrew once per SIGWINCH, which can stack copies of a frame in the
  scrollback.
- **Acceptance:** (1) A burst of 30 changes in 300 ms gives at most 5 sends (⌈300 / 80⌉ + 1), the last one the final
  grid, sends at least 80 ms apart. (2) A lone change is sent at once. (3) An unchanged grid is not sent again.
  (4) After a close a pending send is dropped. (5) A 30-frame animation of the view on a real shell
  gives at most ⌊elapsed / 80 ms⌋ + 2 sends, and the PTY ends with the final grid (`stty size`). (6) A zoom right after a frame change reaches
  the PTY at once.
- **Source:** `docs/slp/briefs/50-peer-x2b.md`; `Packages/TerminalKit/Sources/TerminalKit/Resize/`,
  `Session/KiteTerminalSession+View.swift`, `TerminalKitTiming.swift`.
- **Verification hint:** `Resize/TerminalResizeCoalescingTests.swift`, `Resize/TerminalResizeThrottleTests.swift`
  (1–4, fake clock), `Resize/KiteSessionResizeCoalescingTests.swift`
  (4–6, real shells). Live: LC1 A-3 (Claude Code and Codex while the window is dragged, the sidebar toggled and the
  window maximized).

### FR-TERM-36 · Agent output fidelity (fixture suite)
- **Statement:** Output written the way Claude Code (Ink) and Codex (ratatui/crossterm) write it shall look and
  behave correctly: (1) a spinner loop repainted in place inside DEC 2026 brackets leaves the
  transcript once, in order, on the screen and in the scrollback, and one input box after keystroke redraws; (2)
  `CSI 2 J` + `CSI 3 J` + home and a reprint leave no scrollback; (3) truecolor, 256-colour, dim, italic,
  strikethrough and curly underline reach their cells; (4) history inserted above an inline viewport with
  `DECSTBM 1;n` + `CR LF` (and RI while the viewport moves down) reaches the scrollback in order and the viewport and
  cursor stay; (5) the alternate-screen overlay (DEC 1007) turns a wheel notch into arrow keys and leaves the history
  alone; (6) `CSI ? u` + DA1 gets only the DA1 reply, OSC 10/11 report the theme colours, DSR 6 and DECRQM 2026 are
  answered; (7) a view scrolled up keeps its top line during the spinner loop; (8) agent text takes the cells the
  agent assumes (NFC and NFD Vietnamese, VS16 emoji, a ZWJ sequence, CJK, the agent glyphs); (9) each agent glyph
  comes from a text font (never colour emoji) and stays inside its cell in all four faces, with the system font and
  Menlo; (10) a streaming frame (feed and draw) stays within `AgentFixtureLimits.maxStreamingFrameMilliseconds` at the
  95th percentile.
- **Rationale:** Step 50 §7 ("terminal first"): Kite is judged by how the two agents look in it.
- **Acceptance:** Each item is a test on hand-written fixtures (no output of the real tools). Defects
  measured on today's code are known issues listed in `AgentKnownIssues` and the reports. Fixed in step 50 X4: (8)
  VS16 on the Kite engine (FR-TERM-50); (9) `⏺` and `✳` from Apple Color Emoji on the Kite engine, the Zapf Dingbats
  spinner glyphs and Apple Symbols' `●` 1–2 pt wider than the cell (FR-TERM-51);
- **Source:** `docs/slp/briefs/50-peer-x1b.md`; plan `docs/slp/reports/50-terminal-comfort.md` §7.1, §7.2 (A5, A9,
  A12).
- **Verification hint:** `Packages/TerminalKit/Tests/TerminalKitTests/AgentFixtures/` (fixtures,
  the tests); numbers, defect list and renders in `docs/slp/reports/50-peer-x1b.md`. Live: LC1 agent steps.

### FR-TERM-50 · A VS16 emoji takes two cells
- **Statement:** On the Kite engine, U+FE0F (VS16) right after a one-cell scalar with the Emoji property (a
  text-default emoji such as `☑` U+2611, `⚠` U+26A0, `❤` U+2764; `UnicodeWidthTable.narrowEmoji`, generated from
  Unicode 15.0.0 `emoji-data.txt`) makes that character a wide pair of 2 cells, the width Ink's string-width uses. It widens only when the base was just printed and the next column is on the row (cursor right after
  the base, no wrap pending; in insert mode the row shifts right by one); a base at the last column, after a cursor
  move, a base that is no emoji, or one already wide keeps its width. U+FE0E (VS15) never changes a width (a wide
  emoji stays 2, as string-width counts it). This replaces ADR 0031 D4's "VS16 does not widen".
- **Rationale:** Step 50 X4 (defect 3 of `docs/slp/reports/50-peer-x1b.md`): agents count `☑️` as 2, so a box border
  after it moved one cell left on the Kite engine.
- **Acceptance:** (1) `☑️ done` and `⚠️ warn` take 7 cells. (2) VS15, a letter + VS16 and a wide
  emoji + VS16 keep their width. (3) At the last column the base stays 1 cell; a pair ending at the last column sets
  the pending wrap. (4) A wide character under the new tail is blanked whole; insert mode shifts the row. (5) The pair
  reflows whole and round-trips, selection copies the sequence once, search finds it as one character, and it keeps
  its width in the scrollback.
- **Source:** `docs/slp/briefs/50-peer-x4a.md`; plan `docs/slp/reports/50-terminal-comfort.md` §7.2 A5.
- **Verification hint:** `TerminalCoreTests/Screen/EmojiPresentationTests.swift` (all); golden
  `vs16-widens-text-default-emoji`; `UnicodeWidthTests.narrowEmojiAreTheOneCellEmoji`;
  `AgentCellWidthTests.textTakesTheCellsTheAgentAssumes`.

### FR-TERM-51 · Agent glyphs come from a text font, inside their cell
- **Statement:** The terminal font's cascade (`TerminalKitDefaults.fallbackFontNames`) is STIX Two Math
  for `⎾ ⎿` only (cell-fitted), then Menlo (`monospacedSymbolFontName`), Apple Symbols and Zapf Dingbats; a font that
  is not installed is skipped. On the Kite engine a scalar the face lacks comes from the face's cascade in order, then
  CoreText's fallback; when that is a colour emoji font and the scalar is one cell wide (default text presentation,
  such as `⏺` U+23FA and `✳` U+2733), the first font of the face's default cascade without colour glyphs is used
  instead. A scalar with default emoji presentation (2 cells) and a scalar followed by VS16 (a shaped cluster) keep
  the emoji font.
- **Rationale:** Step 50 X4 (defects 2, 5, 6 of `docs/slp/reports/50-peer-x1b.md`): Claude Code's bullets, spinner and
  result markers must look like text, one cell wide, in every face of the system font and Menlo.
- **Acceptance:** (1) Every agent glyph of `AgentTextFixture.agentGlyphs` comes from a non-colour font and its ink
  stays inside its cell (± 1 device pixel) in the four faces, with the system font and Menlo. (2) The engine draws `⏺ ✳ ☑ ⚠` from a text font in every
  face; `😀` and `☑️` keep the colour font. (3) The spinner glyphs `✢ ✳ ✶ ✻ ✽` come from Menlo in every face of the
  system font on the Kite engine.
- **Source:** `docs/slp/briefs/50-peer-x4a.md`; plan §7.2 A5.
- **Verification hint:** `AgentGlyphTests.glyphsComeFromATextFontAndStayInsideTheirCells`;
  `Render/TerminalGlyphFallbackTests.swift` (all); `TerminalFontCascadeTests`; renders `agent-glyphs-*`,
  `agent-claude-*`, `agent-text-*` (report 50-peer-x4a).

### FR-TERM-45 · Drop files and text on a terminal
- **Statement:** A file URL or text drop on a terminal tab (from Finder, another app, Kite's file tree or Kite's
  editor) shall type at the cursor, as a paste (bracketed when the program set mode 2004; otherwise the multi-line
  question and the size limit of FR-TERM paste apply): for files, each full path escaped for a POSIX shell
  (`TerminalShellEscaping`: a backslash before every ASCII character other than letters, digits and `/ . _ - + , : @
  %`; characters past ASCII as they are; a path with a control character in single quotes), several joined by one
  space, then one trailing space; for text, the text. While such a drag hovers, the view shows an accent edge and wash
  (`TerminalDropHighlightView`); other drags (an image alone, a project rail tile) get no highlight and do nothing.
  The drop puts keyboard focus in that terminal. A tab whose shell is not running (not started, exited, failed) takes
  no drop. File tree rows drag their file URL; a drag that starts on a row that is not selected selects that row
  first (Finder's rule, FR-TREE-24); rename is unchanged.
- **Rationale:** Step 50 W2: give Claude Code a file or screenshot by dropping it.
- **Acceptance:** (1) escaping fixtures, read back by a real `sh`; (2) through the drag-destination
  methods: files → escaped bytes, bracketed when asked; text → text; image alone → no highlight, nothing; in-app text
  only from a text view; drag exit removes the highlight; focus moves to the terminal; the highlight never takes a
  click; (3) with a real shell: no drop before the start or after the exit; (4) the tree row's drag carries
  the file URL; (5) renders of the highlight, light and dark.
- **Source:** brief `docs/slp/briefs/50-peer-3.md`, `50-peer-x3b.md`; plan §7.2 A8 (escaper shared).
- **Verification hint:** `Packages/TerminalKit/Tests/TerminalKitTests/Transfer/` (`TerminalShellEscapingTests`,
  `TerminalTransferContentTests`, `TerminalDropTests`, `TerminalTransferSessionTests`);
  `AppTests/TerminalTransferAppTests.swift::treeRowDragCarriesTheFileURL`; renders `s50-drop-*`. Live: LC1 A-7.

### FR-TERM-46 · ⌘V of copied files and of images
- **Statement:** ⌘V in a terminal shall paste, in this order of what the pasteboard holds: file URLs (⌘C on files in
  Finder) as their escaped full paths (FR-TERM-45's text), not the file name Finder adds as text; else text, as before;
  else, with only an image and Settings → General → AI agents → "⌘V pastes images into AI agents" on (FR-SET-35),
  ⌃V (0x16) when
  Claude Code or Codex runs in the tab's foreground (`TerminalForegroundActivity.runsAIAgent`: a resolved executable
  path component `claude` or `codex`, the latter covering the npm vendor and Homebrew layouts), so the agent reads the
  image itself; anywhere else a short localized hint at the bottom of the terminal ("Images can only be pasted into
  Claude Code or Codex: press ⌃V there"), announced to VoiceOver, gone after `TerminalKitTiming.pasteHintDuration`
  (4 s), never taking a click or focus. With the switch off, or a tab whose shell is not running, an image alone does
  nothing.
- **Rationale:** Step 50 A8; Supervisor decision 2026-11-15 (§6.1 item 3).
- **Acceptance:** through the view's paste action: copied files → escaped paths (bracketed when asked);
  image + agent → `0x16` only; image elsewhere → hint, no bytes, hit-testing passes through, focus stays, hint goes;
  text + image → text; switch off → no ⌃V, no hint; exited tab → nothing; the Kite engine's Paste item is enabled for
  files and images. Codex rule fixtures (npm vendor, Homebrew formula and cask). Renders of the hint, EN and VI, light
  and dark.
- **Source:** `docs/slp/briefs/50-peer-x3b.md`; `TerminalTransferController`,
  `TerminalGridView+Paste`, `CodexExecutableRule`.
- **Verification hint:** `TerminalPasteTransferTests`, `CodexExecutableRuleTests`; renders `s50-imagehint-*`. Live:
  LC1 A-7.

### FR-TERM-47 · The terminal's identity in the shell environment
- **Statement:** Every shell shall get `TERM_PROGRAM` = the app's bundle name (`CFBundleName`, "Kite")
  and `TERM_PROGRAM_VERSION` = its short version, from the App's bundle (`TerminalProgramIdentity(bundle:)`, never a
  literal in TerminalKit), and none of the variables another terminal or multiplexer left in the environment Kite was
  started from (one list, `TerminalEnvironmentKey`: prefixes `TERM_PROGRAM`, `LC_TERMINAL`, `ITERM_`, `KITTY_`,
  `WEZTERM_`, `ALACRITTY_`, `GHOSTTY_`, `VSCODE_`, `KONSOLE_`, `ZELLIJ`; names `TERM_SESSION_ID`, `WT_SESSION`,
  `WT_PROFILE_ID`, `TERMINAL_EMULATOR`, `VTE_VERSION`, `COLORFGBG`, `WINDOWID`, `TMUX`, `TMUX_PANE`, `STY`). An
  explicit environment override still wins. Nothing else is removed. Values are never logged.
- **Rationale:** Step 50 A10; Supervisor decision 2026-11-15 (§6.1 item 1).
- **Acceptance:** builder tests: set; overriding an inherited value; the whole strip list; no identity → nothing set,
  the list still stripped; empty version → name only; look-alikes and the user's own variables kept; override wins.
  The App reads name and version from its Info.plist.
- **Source:** `TerminalEnvironmentBuilder`, `TerminalEnvironmentKey`, `TerminalProgramIdentity`,
  `App/Models/Terminal/TerminalProgramIdentity+Bundle.swift`, `AppEnvironment.terminalSessionProvider`.
- **Verification hint:** `TerminalEnvironmentIdentityTests`; `AppTests/TerminalTransferAppTests.swift::
  identityComesFromTheBundle`. Live: LC1 A-4 (which channel each agent picks under `TERM_PROGRAM=Kite`).

### FR-TERM-37 · Each tab knows whether its agent is working, needs you or is idle
- **Statement:** A session shall report OSC 9;4 progress (`ESC ] 9 ; 4 ; state [; value] BEL/ST`,
  states 0 remove, 1 set, 2 error, 3 indeterminate, 4 warning; value clamped to 0–100; a bad state or value ignored),
  plain OSC 9 text and OSC 777 `notify ; title ; body` (the body keeps its `;`) as `TerminalAgentSignal`s, parsed by one
  parser (`TerminalAgentSignalParser`), text sanitized and capped like a title (NFR-SEC-11), never logged. OSC 9 whose
  first field is another ConEmu subcommand (1–12, e.g. `9;9;<cwd>`) is no notification. Each tab's state (`TerminalAgentState`) shall be:
  **needs attention** after a bell, OSC 9, OSC 777 or the end of a long command (FR-TERM-38) in a tab not seen (not
  in view per the bell rule, or Kite inactive), cleared when the tab is seen or typed in; else **working** after 9;4
  set, indeterminate, error or warning, ended by 9;4 remove, the command's or shell's end, or
  `Timing.terminalAgentWorkingStale` (30 s) without output; else **idle**.
- **Rationale:** Step 50 A3 (plan §7.2): Claude Code and Codex report progress and ask for approval through these
  sequences; the engine ignored them (Supervisor decision 2).
  One model feeds the notifications (FR-TERM-38), the pill marks (X5) and step 51's menu bar.
- **Acceptance:** (1) Each 9;4 state, bad values, plain 9 versus 9;4, ConEmu subcommands, 777 with `;` in the body,
  caps and sanitizing. (2) Every case whole and split at each byte, BEL and ST, in order, one `.output`
  per chunk. (3) State machine on a fake
  clock: working, stale end, needs-attention precedence, clearing on view, input, Kite's activation.
- **Source:** `docs/slp/briefs/50-peer-x3a.md`; `Packages/CoreKit/Sources/CoreKit/TerminalAgent*.swift`,
  `Packages/TerminalKit/Sources/TerminalKit/Agent/`,
  `Sources/TerminalCore/Host/TerminalScreen+AgentSignals.swift`, `App/Models/Terminal/TerminalAgentTracker.swift`,
  `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel+AgentState.swift`.
- **Verification hint:** `TerminalKitTests/Agent/TerminalAgentSignalParserTests.swift` (1),
  `TerminalAgentSignalEngineTests.swift` (2), `TerminalCoreTests/Host/AgentPayloadQueueTests.swift` (2),
  `AppTests/TerminalAgentTrackerTests.swift`, `TerminalAgentStateTests.swift` (3). Live: LC1 A-4, A-5.

### FR-TERM-38 · A background tab that needs you notifies, and one click brings you to it
- **Statement:** While Settings → General → AI agents → Notify when a background tab needs attention is on (FR-SET-33)
  and macOS
  allows it, a tab that becomes "needs attention" (FR-TERM-37) shall post a local notification: title "<project> —
  <tab>", subtitle OSC 777's title, body the program's text, "Bell", or "Command finished (exit N) after M s" for a
  command at an integrated shell's prompt that ran at least the threshold (off without shell integration); never
  command text otherwise; the system default sound. At most one per tab per `Timing.terminalNotificationInterval`
  (10 s): later triggers in the window fold into one posted when it ends; a tab's notification replaces its last one
  and is removed (and a folded one dropped) once the tab is seen or closed. Clicking it activates Kite; for a tab that
  still exists, its project becomes active in its window, the window comes forward, the Terminal tool window shows,
  the tab is selected and its terminal takes the keyboard; a closed tab or project only activates Kite. While Kite is
  inactive the Dock icon shows the number of tabs that need attention (none while the setting is off).
- **Rationale:** Step 50 W4 (brief 50-peer-5; Supervisor decision 2026-11-14 item 2): Claude Code rings or notifies
  while Kite is in the background, and the user should get there in one click.
- **Acceptance:** (1) Each trigger in view, not in view, Kite inactive. (2) Long command over and under the
  threshold; shell integration off gives none. (3) Rate limit and folding. (4) Denied or never asked: nothing posted,
  no question at a trigger. (5) Click routing incl. closed tab and project; hosted: the keyboard lands in the tab's
  terminal. (6) Dock badge count. (7) Content EN and VI.
- **Source:** `docs/slp/briefs/50-peer-5.md`, `50-peer-x3a.md`; `App/Services/Terminal/TerminalAttentionCenter.swift`,
  `TerminalNotificationRouter.swift`, `UserNotificationCenterPoster.swift`, `AppKitDockBadge.swift`,
  `App/Models/Terminal/Attention/TerminalNotification*.swift`, `Packages/CoreKit/Sources/CoreKit/LocalNotification*.swift`.
- **Verification hint:** `AppTests/TerminalAgentStateTests.swift` (1–4, 6), `TerminalNotificationThrottleTests.swift`
  (3), `TerminalNotificationRouterTests.swift`, `TerminalNotificationClickHostedTests.swift` (5),
  `TerminalNotificationContentTests.swift` (7). Live: LC1 A-4 (Kite in the background; click the notification).

OSC 52 clipboard handling and title reports are security requirements: see
[NFR-SEC-03 and NFR-SEC-04](03-non-functional.md#sec--security). Process reaping: see
[NFR-REL-05](03-non-functional.md#rel--reliability).

---

### FR-TERM-55 · Agent tool paths and bare paths open in the editor
- **Statement:** A ⌘-click on a path an agent printed shall open that file in Kite's
  editor, as `path:line:col` does (FR-TERM-26): an agent tool line `Verb(path)` or `Verb(path:line[:col])` (Claude
  Code's `Update(App/Foo.swift)`, `Read(src/a.ts)`; a verb is an ASCII letter then ASCII letters, digits or `_`;
  only the path inside the parentheses is the link), and a bare path without a line that has a `/` and a last
  component with an extension of ASCII letters and digits with a letter (`a/b.swift`, `./x.ts`, `/abs/x.c`), which
  opens at line 1. Such a path opens **only** when it resolves (shell folder, then project root, symlinks resolved)
  to an existing regular file inside the session's project; outside the project, with no project, or when missing,
  nothing happens (no Finder, nothing launched). While ⌘ is held over one, its cells are underlined (with the path
  as tooltip) only once that check, off the main actor, found it; the check runs again after
  the pointer leaves. Every FR-TERM-26 rule stays; URLs and OSC 8 links win; paths with spaces, `1.2.3` and `.env`
  are not links; the detector's work stays linear. An absolute path naming a folder opens in Finder (FR-TERM-107).
- **Rationale:** Step 50 A6: Claude Code and Codex print the files they touch without a line; ⌘-click on them is the
  shortest way from the agent's work to the code. Bare paths match plain text often, so only real project files
  become links.
- **Acceptance:** (1) detector fixtures: `Verb(path)`, `Verb(path:12)`, `Verb(path:3:7)`, bare `a/b.swift`,
  `./x.ts`, `/abs/in/project.swift`, NFC and NFD Vietnamese names, a path with spaces not read as one path, `1.2.3`,
  `.env`, `a.ts(3,5)` and URLs not matched, the cells of the path only, linear work; (2) resolution: inside → editor
  at line 1 (or the printed line), outside / no project / missing / a folder → nothing, a shell folder outside the
  project falls back to the root, `path:line` outside is still revealed; (3) with a spy handler or opener: ⌘-click inside → editor, outside → nothing, missing → nothing; the ⌘-hover underline only
  after the check, under the path's cells, gone with ⌘ up, none for a file that would not open, checked again after
  leaving; the underline takes no click; (4) renders `s50-agentlink-kite-{light,dark}`.
- **Source:** plan `docs/slp/reports/50-terminal-comfort.md` §7.2 A6; brief `docs/slp/briefs/50-peer-x4b.md` items
  1, 2, 4; `TerminalPathLocationDetector+Forms`, `TerminalPathLocationForm`, `TerminalPathLocationResolver`,
  `TerminalPathLinkVerifier`, `TerminalGridView+LinkHover`,
  `TerminalLinkUnderlineView`.
- **Verification hint:** `Packages/TerminalKit/Tests/TerminalCoreTests/Links/PathLocationAgentFormTests.swift` (1);
  `Packages/TerminalKit/Tests/TerminalKitTests/Links/AgentPathResolverTests.swift` (2);
  `GridAgentPathLinkTests.swift` (3); `AppTests/Snapshots/
  TerminalAgentLinkSnapshotTests.swift` (4). Live: LC1 A-9.

### FR-TERM-56 · `file://` links name their line with a `:line` suffix too
- **Statement:** A ⌘-clicked OSC 8 `file://` link (empty host, `localhost` or this Mac's host name)
  inside the project shall open in the editor at the line of its `#L<n>` fragment (FR-TERM-26, T12w) or, without a
  line fragment, of a `:line` or `:line:col` ending its path (`file:///p/a.swift:12`), unless a file whose name
  really ends that way exists. Outside the project the link is revealed in Finder as before (DECISIONS Q5); another
  host is ignored.
- **Rationale:** Step 50 A6: some tools print `file://` links with the line appended to the path.
- **Acceptance:** (1) `TerminalFileLine.splitLineSuffix` fixtures; (2) `:12` and `:12:4` open at that
  line; a fragment still wins.
- **Source:** brief `docs/slp/briefs/50-peer-x4b.md` item 3; `TerminalLinkRouting`, `TerminalFileLine`.
- **Verification hint:** `TerminalFileLineTests.swift::lineSuffixIsSplitOff`, `::noLineSuffix` (1);
  `GridAgentPathLinkTests.swift::osc8FileLinkWithALineSuffixOpensAtThatLine`, `::osc8FileLinkFragmentStillWins` (2). Live: LC1 A-9.

### FR-TERM-57 · The drop highlight never covers a cell
- **Statement:** The drop highlight of FR-TERM-45 shall be drawn in the content padding around the terminal view:
  its 2 pt accent edge and wash lie in a band `TerminalTransferLayout.highlightOutset` (3 pt) wide
  outside the view's frame (1 pt clear of the first column and of the failed-command bars), and nothing is painted
  over the view's cells. It follows the view into another superview and leaves with it; it never takes a click.
- **Rationale:** Step 50 X3b finding: the 2 pt edge drawn inside the view covered the first column's glyphs.
- **Acceptance:** (1) the highlight sits in the terminal's superview, its frame is the view's frame
  outset by 3 pt, its own drawing paints no pixel inside the view's frame and some in the band; (2) renders
  `s50-drop-kite-{light,dark}`.
- **Source:** brief `docs/slp/briefs/50-peer-x4b.md` item 5; report `docs/slp/reports/50-peer-x3b.md`;
  `TerminalDropHighlightView`, `TerminalTransferController`, `TerminalTransferLayout`.
- **Verification hint:** `TerminalDropTests.swift::highlightIsDrawnAroundTheTerminalNeverOverItsCells` (1);
  `AppTests/Snapshots/TerminalTransferSnapshotTests.swift` (2). Live: LC1 A-7.

### FR-TERM-60 · The sparkle starts the last-used agent; its chevron and right-click choose one
- **Statement:** The terminal header's New AI Session control shall be the 24 × 24 sparkle followed by a 14 pt wide
  chevron (`TerminalNewAISessionButton`). One click on the sparkle starts the last-used agent
  (`AIAgentSelection.sparkleAgent`: `terminal.aiLastUsedAgent`, else the default of FR-SET-40); its tooltip names it
  ("New AI Session: Codex (⇧⌘T)"). One click on the chevron, or a right-click on the sparkle, opens the same menu
  (`TerminalAgentMenuItems`): **Claude Code**, **Codex**, **Custom**, the agent the sparkle starts checked. An agent
  the login shell cannot run (`AIToolLocating`, asked when the strip appears; also updated by each start's own check)
  is shown disabled as "<name> — not found"; Custom is enabled while its command is set (FR-SET-40), else disabled as
  "Custom — set it in Settings → General". Picking an item starts it in a new tab and stores it as the last-used agent;
  the File menu item and ⇧⌘T (unchanged in `ShortcutRegistry`) start the last-used agent. Claude Code types `claude`,
  Codex `codex`, Custom the custom command; the tool check, the busy tooltip and the not-found / invalid notices of
  FR-TERM-29 work for each. After a start the keyboard is in the new tab's terminal.
- **Rationale:** Step 50 A2, Supervisor decision 5 (2026-11-15).
- **Acceptance:** (1) selection and menu model: last used wins, default otherwise, Custom without a command starts
  Claude Code, found / undetermined / unchecked offered, not found disabled, Custom only when set, EN and VI titles;
  (2) view model: picking starts and remembers (also across a new window), the shortcut path starts the last-used
  agent, a disabled item does nothing, a missing last-used tool shows the notice; (3) hosted, real events: one click on
  the sparkle opens the tab within 100 ms with the keyboard in it; one click on the chevron and a right-click on the
  sparkle open the menu within 100 ms with the items above; picking from the menu starts the agent with the keyboard in
  its tab; (4) renders.
- **Source:** brief `docs/slp/briefs/50-peer-x5a.md` item 1; `AIAgentChoice`, `AIAgentSelection`, `AIAgentMenuItem`,
  `TerminalTabsViewModel+AgentPicker`, `+AISession`, `TerminalNewAISessionButton`, `TerminalAgentMenuItems`.
- **Verification hint:** `AIAgentSelectionTests.swift` (1); `TerminalAgentPickerTests.swift` (2);
  `TerminalAgentPickerHostedTests.swift` (3); `Snapshots/TerminalAgentPickerSnapshotTests.swift::stripMarks`,
  `agent-menu-open-light` from (3) (4). Live: LC1 A-6.

### FR-TERM-61 · One agent rule finds Claude Code and Codex
- **Statement:** TerminalKit's `AgentExecutableRule` (replacing `ClaudeExecutableRule` and `CodexExecutableRule`)
  shall name a foreground process Claude Code or Codex when a component of its resolved executable path (or its short
  name) is `claude` or `codex`, ignoring case: Claude's Homebrew cask, native installer and desktop app file name;
  Codex's npm vendor binary (`…/@openai/codex/vendor/<triple>/codex/codex`) and Homebrew formula and cask. The App
  maps it (and the process name) through `TerminalAgentKind.detect`, so a Codex tab gets the pill's sparkle and the
  rail's AI badge like a Claude tab, named "Codex running" for VoiceOver and in the rail's hint, and "codex" in the
  expanded row. Claude wins when both run. Only the path is read, never logged.
- **Rationale:** Step 50 A2 item 2 (x3b's Codex rule reused).
- **Acceptance:** rule fixtures for every Claude and Codex path form and for near misses; a Codex tab is marked by
  the path flag and by name, the rail's status names Codex, Claude wins over Codex.
- **Source:** brief `docs/slp/briefs/50-peer-x5a.md` item 2; `AgentExecutableRule`, `LibprocForegroundProcessInspector`,
  `TerminalAgentKind`, `ProjectTerminalStatus`, `TerminalTabsViewModel+Claude`.
- **Verification hint:** `Packages/TerminalKit/Tests/TerminalKitTests/AgentExecutableRuleTests.swift`;
  `AppTests/TerminalPillAgentMarksTests.swift::aCodexTabGetsTheSparkleAndTheRailState`, `::claudeWinsWhenBothRun`,
  `::theRailNamesCodex`; `TerminalPillClaudeTests.swift`. Live: LC1 A-6.

### FR-TERM-62 · Pills show "working" and "needs you"
- **Statement:** A terminal pill shall show its tab's agent state (`TerminalTab.agentState`, FR-TERM-37): **working**
  as a quiet `SecondaryLabel` ring around the leading mark (the sparkle or the running dot), drawn as an overlay so the
  pill keeps today's width; with a percentage (OSC 9;4) the ring shows that share and stands still, without one a 70 %
  arc turns once per 1.6 s, still with Reduce Motion; **needs you** as the bell mark's symbol after the title
  (`bell.fill`, `AccentText`), the one "this tab wants you" mark, also shown for a plain bell mark. VoiceOver says the
  state: "Claude running, Working", "Codex running, Working, 40%", "Needs you" (EN, VI) (the state
  comes from FR-TERM-37).
- **Rationale:** Step 50 A3 marks; Supervisor decision §6.1-2 (Kite's own working mark).
- **Acceptance:** (1) the ring only while working around a mark, the attention mark per state, labels EN and VI;
  (2) the view model's real state from fake sessions drives them; (3) renders of every state, Small and Extra Large,
  light and dark.
- **Source:** brief `docs/slp/briefs/50-peer-x5a.md` item 3; `TerminalPillAgentMarks`, `TerminalPillWorkingRing`,
  `TerminalTabButton`.
- **Verification hint:** `AppTests/TerminalPillAgentMarksTests.swift::theRingShowsOnlyWhileWorkingAroundAMark`,
  `::voiceOverSaysTheState`, `::theTabsStateDrivesTheMarks`; renders `agent-strip-{small,extraLarge}-{light,dark}`.
  Live: LC1 A-4, A-5.

### FR-TERM-63 · The rail tile shows "needs you"
- **Statement:** A project rail tile shall show its attention badge (the bell badge of FR-PRJ-10) while any of the
  project's terminal tabs needs the user (`ProjectRailSnapshot.needsAttention`), as it does for a bell mark; VoiceOver
  adds "a terminal needs you" and the hint and row glyph say "A terminal needs you" (EN, VI). It clears when the tab
  is seen.
- **Rationale:** Step 50 A3 marks.
- **Acceptance:** a tab needing the user sets the snapshot; badge, glyph, VoiceOver value, hint line and tooltip in EN
  and VI; selecting the tab clears it; render.
- **Source:** brief `docs/slp/briefs/50-peer-x5a.md` item 3; `WorkspaceRegistry+ProjectRail`, `ProjectRailItem`,
  `ProjectRailBadge`, `ProjectRailGlyph`, `ProjectRailAccessibility`.
- **Verification hint:** `AppTests/TerminalPillAgentMarksTests.swift::theRailTileShowsNeedsYou`; renders
  `agent-rail-{small,extraLarge}-{light,dark}`. Live: LC1 A-4.

### FR-TERM-70 · Copy Clean copies an agent's text without its drawing
- **Statement:** Each terminal shall offer Copy Clean: in its context menu right after Copy, and as
  Edit > Copy Clean with the `ShortcutRegistry` key ⌥⌘C in both presets (`.terminal` context, shown in Settings →
  Keymap). It puts the selection's text on the pasteboard without box-drawing borders at the line edges (Claude Code's
  rounded `╭ ╮ ╰ ╯ │ ─` frames: border and rule lines dropped, the edge `│` and its one space of padding removed), the
  agent markers `⏺ ⎿ ●` at line start with their hanging indent, and trailing spaces. A block that holds a table
  junction (`┌ ┐ └ ┘ ├ ┤ ┬ ┴ ┼`) is kept as drawn. ⌘C is unchanged. Without a selection the item is disabled and
  nothing is copied; the selection and the keyboard focus stay.
- **Rationale:** Step 50 A11: copying a whole answer brought Ink's indent, the markers and the box borders along.
- **Acceptance:** (1) `TerminalCleanCopy` on fixtures: a Claude-style answer, a boxed input, an indented box with a
  bare rule, a table that keeps its inner `│`, a frame row with an inner `│`, plain text unchanged, the hanging indent
  ending; (2) the menu item after Copy, aimed at the view, disabled without a selection; one action puts
  the cleaned text on the view's pasteboard while plain Copy's text keeps the markers; the selection and first
  responder stay; ⌥⌘C is declined by the view as a key equivalent and sends no byte; (3) both presets bind ⌥⌘C in
  `.terminal` without conflicts; Keymap rows EN and VI; the Edit item with the key, disabled without a focused
  terminal; the action reaches only the focused tab's session; (4) the hosted main menu takes ⌥⌘C with the terminal
  view first responder and the program gets nothing.
- **Source:** brief `docs/slp/briefs/50-peer-x6.md` item 3; plan `docs/slp/reports/50-terminal-comfort.md` §7.2 A11;
  `TerminalCleanCopy`, `TerminalGridView+CopyClean`, `TerminalContextMenu`,
  `TerminalBlockCommands`.
- **Verification hint:** `TerminalCoreTests/Selection/TerminalCleanCopyTests.swift` (1);
  `TerminalKitTests/ShellIntegration/TerminalCopyCleanTests.swift` (2); `AppTests/TerminalCopyCleanShortcutTests.swift`
  (3); `AppTests/KeymapMenuLiveTests+TerminalBlocks.swift` (4). Live: LC1 A-10.

### FR-TERM-71 · Large pastes go through up to 8 MiB
- **Statement:** A paste (⌘V, a drop, an insert) of up to `TerminalLimits.maxPasteBytes` (8 MiB after encoding,
  brackets included) shall be sent whole; a larger one is refused whole with the over-limit notice.
  The PTY writer holds up to
  `PTYLimits.maxPendingInput` (16 MiB, twice the cap) of input the program has not read, so a paste at the cap is
  never refused by the writer.
- **Rationale:** Step 50 A13: the engine refused pastes over 512 KiB, so a big
  log pasted into an agent failed. 8 MiB covers realistic logs; beyond it a file is the better
  route and an unbounded paste could make Kite hold unbounded memory for a program that does not read.
- **Acceptance:** (1) one byte below, at and one byte above the cap, bracketed and not: below and at it
  every byte is sent; above it none is and the notice is shown once with the byte count and the limit; (2) the PTY
  writer takes two pastes at the cap while the program reads nothing; (3) the cap is 8 MiB, inclusive, checked on
  encoded bytes.
- **Source:** brief `docs/slp/briefs/50-peer-x6.md` item 4; `TerminalLimits`, `PTYLimits`, `PasteGuard`.
- **Verification hint:** `TerminalKitTests/Input/PasteCapTests.swift` (1); `PasteCapWriterTests.swift` (2);
  `TerminalCoreTests/Input/PasteGuardTests.swift` (3). Live: LC1 A-7 (a large log into Claude).

### FR-TERM-72 · Decomposed Vietnamese draws like the precomposed form
- **Statement:** Text in NFD (as macOS writes file names) shall take the cells of its NFC form, read
  back as the same letters, copy as sent and be found by NFC and NFD queries. A cell whose base and
  marks compose to one scalar under NFC is drawn as that scalar (the font's precomposed glyph), and other clusters are
  shaped from their NFC form, so NFD draws the very pixels of NFC. The NFD ink stays inside the word.
- **Rationale:** Step 50 X6: x4a saw a stray mark after "Việt" in the NFD row on the Kite engine. It did not
  reproduce at `1554321`; in Menlo the NFD forms of `ở`, `ố`, `ễ`, `ữ` were drawn from stacked marks and differed from
  the NFC glyphs.
- **Acceptance:** for `Tiếng Việt`, `Nguyễn`, `ở đâu`, `quốc ngữ` and an NFD file name: cells and widths
  (1), ink inside the word in the system font and Menlo, light and dark, and Kite pixels equal to NFC (2), select-all
  copy (3), find (4); renders `agent-nfd-kite-{system,menlo}-{light,dark}`.
- **Source:** brief `docs/slp/briefs/50-peer-x6.md` item 1; `TerminalGlyphCache.composedScalar(of:)`,
  `TerminalGridRenderer+Glyphs`.
- **Verification hint:** `TerminalKitTests/AgentFixtures/AgentVietnameseNFDTests.swift`: `cellsHoldTheLettersAndTheNFCWidth`
  (1), `decomposedInkStaysInsideTheWord` (2), `selectAllCopiesTheTextAsSent` (3), `findMatchesNFCAndNFDQueries` (4).

### FR-TERM-73 · An OSC 9 text with bidi controls or Vietnamese still signals
- **Statement:** An OSC 9 notification whose text holds U+202E or other bidi controls, or Vietnamese, shall fire one
  "needs you" signal with the controls stripped, however the PTY splits the bytes.
- **Rationale:** x3a saw no signal once for a text with U+202E.
- **Acceptance:** OSC 9 and OSC 777 `notify` with Vietnamese text (NFC and NFD), U+202E, emoji and `;` in the body,
  fed whole, split at every byte and in 1-byte chunks, BEL and ST: one `.attention` with the
  sanitized text, and the text printed around the OSC is on the screen unchanged.
- **Source:** brief `docs/slp/briefs/50-peer-x6.md` item 2, `docs/slp/briefs/50-peer-f1.md` item 3; report
  `docs/slp/reports/50-peer-x3a.md`.
- **Verification hint:** `TerminalKitTests/Agent/TerminalAgentSignalBidiTests.swift`,
  `TerminalAgentSignalSplitTests.swift`.

### FR-TERM-80 · Terminal pills fit their titles
- **Statement:** A terminal pill shall be as wide as its content: the display title (tail-truncated as before), the
  state mark (running dot, sparkle, or exited mark), the bell / "needs you" mark and the close button's room, with
  the pill's insets (`TerminalPillMeasure`, measured in the strip's own layout pass, the title at the selected
  weight), kept within `Layout.terminalTabInlineMinWidth` and `Layout.terminalTabMaxWidth`. While space runs out, the
  pills with long titles shrink equally (the short ones keep their width) down to `Layout.terminalTabMinWidth`; the
  strip scrolls only once even that does not fit. The selected pill keeps its raised plate, the others their faint
  outline and hover plate. All sizes scale with the UI text size.
- **Rationale:** Step 50 L1 / W5: fixed-width slots left dead room after short titles ("Kite", "Tests") and fewer tabs
  fit before the overflow.
- **Acceptance:** (1) a short title is not padded beyond the floor, a long one is capped and truncated; (2) the long
  titles share the room the short ones leave; (3) with every title long the rule is the step 42 one; (4) the measure
  covers the pill SwiftUI draws (no title that fits is truncated) at Small, Medium and Extra Large, with every mark;
  (5) inline pills are drawn at those widths; (6) renders light and dark, Small and Extra Large, EN and VI.
- **Source:** brief `docs/slp/briefs/50-peer-x5b.md` item 1; plan `docs/slp/reports/50-terminal-comfort.md` §2 L1;
  `TerminalPillMeasure`, `TerminalTabWidth.cap`, `TerminalTabStripLayout`, `TerminalTabBarView`, `TerminalTabButton`.
- **Verification hint:** `AppTests/TerminalPillFitTests.swift` (inline cases); `AppTests/TerminalPillFitHostedTests.swift::theMeasureCoversTheDrawnPill`,
  `::inlinePillsAreDrawnAtTheirFittedWidths`; `AppTests/TerminalPillExtentTests.swift`; renders `fit-strip-*`,
  `p-tabs-*`.

### FR-TERM-81 · The overflowing strip shows whole fitted pills; the agent chevron hides
- **Statement:** While the pills scroll, each keeps its fitted width (at most `Layout.terminalTabMinWidth`) in a
  viewport as wide as the widest run of whole pills; scrolling rests on pill boundaries, each resting position shows
  as many whole pills as fit, and the room after them at rest draws nothing (`TerminalPillRow`). The overflow buttons,
  the edge fades, scroll-to-selected and the first layout (no later jump) work as before (the step 42 and 43
  rules). The New AI Session chevron hides while the pills scroll (its room goes to the pills; a right-click on the
  sparkle still opens the agent menu), so the minimum window still shows two whole pills.
- **Rationale:** Step 50 W5 item 2; x5a blocker (Lead decision 2026-11-16, option b).
- **Acceptance:** (1) every shown pill whole at every resting position, every pill revealable; (2) at least two
  whole pills at 362 pt (Medium and Extra Large, EN and VI titles); (3) the hosted strip's viewport is the model's and
  the room after the whole pills is blank; (4) the first layout already rests on the selected pill; (5) the control
  is the sparkle alone while scrolling, and a right-click on it opens the agent menu.
- **Source:** brief `docs/slp/briefs/50-peer-x5b.md` items 0 and 2; `TerminalPillRow`, `TerminalTabStripOverflow`,
  `TerminalHeaderButtons`, `TerminalNewAISessionButton`.
- **Verification hint:** `AppTests/TerminalPillFitTests.swift` (overflow cases);
  `AppTests/TerminalPillFitHostedTests.swift::theOverflowingStripShowsOnlyWholePills`, `::theChevronHidesWhileThePillsScroll`;
  `AppTests/TerminalPillInteractionHostedTests.swift::whileThePillsScrollARightClickOnTheSparkleOpensTheAgentMenu`;
  `TerminalTabStripOverflowTests`, `TerminalTabStripFirstLayoutTests`, `TerminalTabOverflowLabelInkTests`; renders
  `p-tabs-overflow-*`, `fit-strip-*`.

### FR-TERM-82 · A changing title does not make the strip jitter
- **Statement:** A pill's width change (its title or a mark changed) shall be applied without animation and at most
  once per `Timing.terminalPillWidthInterval` (2 s) per pill: a change after a quiet interval applies at once, later
  ones in the interval fold into one applied when it ends (`TerminalPillWidthThrottle`). A new pill takes its width
  at once. While the pointer is in the strip, the inline widths stay frozen as before (UX1-07).
- **Rationale:** Step 50 W5 item 3: Claude Code sets its task (with a spinner) as the title several times a second.
- **Acceptance:** (1) pure: new pills at once, one change per interval, the last value at its end, per pill;
  (2) hosted: a title changing every 100 ms moves the next pill at most twice in 2.8 s, never through in-between
  positions, ending at the last title's width.
- **Source:** brief `docs/slp/briefs/50-peer-x5b.md` item 3; `TerminalPillWidthThrottle`, `TerminalTabBarView`.
- **Verification hint:** `AppTests/TerminalPillWidthThrottleTests.swift`;
  `AppTests/TerminalPillFitHostedTests.swift::aChangingTitleMovesTheStripAtMostOncePerInterval`. Live: a real Claude
  Code session's title (LC1).

### FR-TERM-87 · "New output" pill while reading the scrollback
- **Statement:** While the viewport is scrolled up on the main screen and output changes a screen
  row below the view or adds lines, a capsule "New output ↓" (EN) / "Có kết quả mới ↓" (VI) shall show at the bottom
  centre of the terminal, clear of the overlay scroller and above the image paste hint. A click returns to live
  (`moveViewport(.bottom)`, as ⌘End, FR-TERM-39) on the first click, without taking the keyboard focus or starting a
  selection. It hides at once when the viewport reaches the bottom by any route (click, ⌘End, page down, wheel, knob,
  typing) and on the alternate screen. Output at the bottom or inside the view never shows it. Streaming output
  causes no extra snapshot or redraw. The pill uses the small system font (it does not
  follow the App's UI text size, like the find bar and paste hint), and it covers part of the bottom row while shown.
- **Rationale:** Supervisor decision "New output below pill" (`docs/DECISIONS.md`): streaming agent output arrives
  unseen while the user reads above.
- **Acceptance:** (1) pure state: shows only when scrolled up with output below, clears at the bottom, never on the
  alternate screen or for output at the bottom; (2) hosted: each clear route, focus kept after a click, a press
  released outside does nothing, hover dropped on hide, placement, VoiceOver button; (3) render
  EN/VI, light/dark, rest/hover with AA contrast.
- **Source:** brief `docs/slp/briefs/KX-05-new-output-pill.md`; report `docs/slp/reports/KX-05-new-output-pill.md`;
  `TerminalNewOutputIndicator`, `TerminalNewOutputPill`, `TerminalGridView+NewOutput`.
- **Verification hint:** `TerminalKitTests/NewOutput/TerminalNewOutputIndicatorTests.swift`,
  `TerminalNewOutputPillTests.swift::aClickGoesToThePillReturnsToLiveAndKeepsTheFocus`;
  `AppTests/Snapshots/TerminalNewOutputSnapshotTests.swift`. Live: a streaming agent while scrolled up (LC1).

### FR-TERM-83 · A menu bar icon shows the AI sessions' state at a glance
- **Statement:** While Settings → General → "Show AI sessions in the menu bar" is on (FR-TERM-86), Kite shall show one
  status item in the macOS menu bar, a template image that follows light, dark and the menu bar's tint, in one of
  three states (`MenuBarIconState`): **attention** when any AI session needs the user or ended in an error (FR-TERM-84),
  else **working** when any works, else **idle** (also with no session). No count is drawn beside the icon; its VoiceOver label carries
  the counts ("Kite: no AI sessions", "Kite: 2 AI sessions, 1 needs you"; the app name from the bundle). The icon
  belongs to the running app: quitting Kite removes it; there is no helper or login item.
- **Rationale:** Step 51 (brief `51-menu-bar-sessions.md`; DECISIONS 2026-11-20 "Menu bar AI sessions"): a glance at
  the menu bar tells whether an agent waits for the user, while Kite is in the background.
- **Acceptance:** (1) precedence: needs you (and error, step 52) over working over idle, empty is idle; (2) VoiceOver
  label EN and VI with plurals; (3) the status item's three template images, light and dark (P2); (4) hidden while the setting is off,
  gone on quit (P2).
- **Source:** `App/Models/MenuBar/MenuBarIconState.swift`, `MenuBarSessionsSnapshot.swift`, `MenuBarSessionText.swift`,
  `App/ViewModels/Sessions/MenuBarSessionsViewModel.swift`; the status item: `App/Services/MenuBar/MenuBarStatusItemController.swift`
  (follows the view model with `withObservationTracking`), `AppKitMenuBarStatusItemHost.swift` (square
  `NSStatusItem`), `App/Constants/ImageAssetName.swift`, `App/Resources/Assets.xcassets/MenuBar{Idle,Working,
  Attention}.imageset` (hand-drawn SVG, template, vector kept); wired in `App/Composition/AppEnvironment+MenuBarSessions.swift`,
  started by `KiteApp` with the first window.
- **Verification hint:** `AppTests/MenuBarSessionsSnapshotTests.swift::theIconShowsNeedsYouThenWorkingThenIdle` (1),
  `MenuBarSessionTextTests.swift::iconLabels` (2); `AppTests/MenuBarStatusItemControllerTests.swift::
  theIconFollowsTheSessions` (1, 2 on the item), `MenuBarSessionsWiringTests.swift::theIconsAreTemplateImages` and
  renders `s51-icons-{light,dark}` (3); `MenuBarStatusItemControllerTests.swift::theSettingAddsAndRemovesTheItem`,
  `::hiddenAtLaunchNoItem` (4, hidden). Gone on quit: by construction (the item belongs to the process; no helper,
  no login item), not testable in the hosted app.

### FR-TERM-84 · The menu bar lists each running AI session by project, with its state and time
- **Statement:** The menu bar popover shall list one row per terminal tab that runs Claude Code or Codex now (the
  rail poller's last round, `agentKind(ofTab:)`, on a running shell), grouped by open project in rail order (the
  rail's name), tabs in tab order; a project without one has no group.
  - **Order (step 52):** the rows that need the user (Needs you, Error) come first, inside a group and across groups
    (a group with such a row comes first); each part keeps rail and tab order.
  - **Header (step 52):** "project · branch": the project's name, then its branch (the workspace's HEAD text as
    the sidebar's `BranchAccessory` gives it: "main", "Detached at 1a2b3c4"; the name alone without a repository),
    shown once for the group (DECISIONS 2026-11-24 "the branch is shown once, in the group header"). The name keeps
    priority (cut in its middle only when it alone is too wide); the branch takes what is left, at most
    `Layout.menuBarHeaderBranchMaxWidth`, cut at its end, hidden below `Layout.menuBarBranchMinWidth`. A group's
    header is left out when the group has one session whose name equals the project's name, compared without case
    (Kite starts Claude Code with `--name <project folder>`); when such a group follows another, a hairline parts it
    from the group above.
  - **Row, line 1:** the session's name: the tab's custom name, else its title without the agent's leading status
    glyph (`AgentTitle`: Claude Code's ◐ ◑ ✳, a Codex braille or ◐◓◑◒ spinner); a title that is only a glyph gives the
    tab's `claudeSessionName`, else the agent's name. Then the state chip (**Working**, **Needs you**, **Idle**,
    **Error**; asset colours, light and dark; Idle the quietest, secondary text on the hover plate) and the time of
    the last activity ("now", "4 min", "2 h").
  - **Row, line 2:** a context bar with "62% · 124k/200k" (tokens only, "124k tokens", when the model's window is
    unknown or smaller than the tokens in use: no bar, no percentage, never over 100%; nothing without context), the
    model's short name ("Opus 5.5" from "claude-opus-5-5", "GPT-5 Codex" from "gpt-5-codex"; another id as it is, cut to
    `Limits.menuBarModelNameLength`; the agent's name when unknown) and the activity: the wait reason
    ("Waiting: permission") or, while working, "Running <tool>". Rows show no branch (the header does), except the
    row of a group whose header is left out: at the end of its line 2, under the time, the project's branch. The
    branch yields first: the line's text gets its whole width, the branch what is left (at most
    `Layout.menuBarBranchMaxWidth`, cut at its end, hidden below `Layout.menuBarBranchMinWidth`), so it never cuts
    "Running Bash" or the wait reason (`MenuBarLineSplit`). Every row's VoiceOver label still ends with "branch
    <name>". The bar is the accent,
    amber from `Limits.menuBarContextWarningFraction` (80%) and red from `Limits.menuBarContextCriticalFraction`
    (95%). Only tool names and wait reasons, never any text of the session (DECISIONS 2026-11-21, D2). "k" and "M"
    come from the string table.
  - **State (step 52, `MenuBarSessionRules`),** the first source that applies: (1) the tool's status from its files
    (FR-TERM-89): waiting → Needs you with its reason, working → Working, idle → Idle, failed → Error; Kite seeing the
    tab does not end a waiting status; (2) the bell mark or Kite's own "needs you" → Needs you; (3) OSC 9;4 working →
    Working with its percentage; (4) the title glyph: busy → Working, idle (✳) → Idle; (5) output within
    `Timing.menuBarOutputRecency` (10 s) → Working; (6) Idle.
  - **Time (step 52),** the first one known: the tool's status time; the tab's last state change
    (`TerminalTab.agentStateSince`, unless it predates the agent); the tool's last activity, else the tab's last
    output (`lastOutputAt`, stamped without a redraw); when the agent was first seen (`agentSeenSince`: its process
    start time when known, else the probe round that first saw it). Each row's time is its own.
  - **Facts:** read in the rail poller's round for each agent tab, only while the icon is shown (FR-TERM-86):
    the session names its agent process (`AgentProcessReporting`), the injected `AgentSessionFactsReading` reads its
    facts off the main actor, and the tab keeps them (`TerminalTab.agentFacts`, written only on a change).
  The times move when the popover opens and once per `Timing.menuBarSessionsRefresh` (60 s) while it is open; nothing
  ticks while it is closed. An agent that ends drops off at the next poll round; a shell that exits drops at once.
  With no session the popover says "No AI sessions running". Data comes from what Kite tracks plus, from step 52, a
  read-only list of fields in the AI tool's own local session files (FR-TERM-89); no network.
  *Amended 2026-11-21 (S52):* the PO asked for context used and real state, noting that the rows lacked
  facts such as how much context was used; the tool's local files are the only source (DECISIONS 2026-11-21 "Menu
  bar reads AI session files").
- **Rationale:** Step 51: which session is where, and which one waits, without opening each project window.
- **Acceptance:** (1) groups in rail order, rows in tab order, only agent tabs; (2) an ended agent and an exited
  shell drop; (3) bell and needs you read "Needs you"; (4) time from the state change, else from the first sighting,
  on a fake clock; (5) state, duration and VoiceOver texts EN and VI; (6) popover renders: empty, one working, mixed
  with needs you, many projects, light and dark, default and largest text size (P2); (7, step 52) the state and time
  rules in their order, a waiting file not fading when the tab is seen, and the PO's screenshot (glyph titles, no
  state change, one seen time) giving Working on the busy row and each row its own time; (8) needing rows first with
  their targets kept, and the header rule; (8b) the header says "project · branch", only a header-less group's
    row shows the branch, every row's VoiceOver label keeps it, and the line's text never yields width to it; (9)
    glyph parsing, model short names, chip, time, token, context, activity
  and VoiceOver texts EN and VI; (10) facts read per agent tab with the process start as the seen time, nothing read
  while the icon is hidden, unchanged facts and output chunks redraw nothing; (11) renders `s52-panel-*` in EN and
  VI, with the screenshot and every state with a known, unknown and no context window.
- **Source:** `App/Models/MenuBar/MenuBarSession*.swift` (`MenuBarSessionRules.swift`: state and time), `AgentTitle.swift`,
  `MenuBarModelName.swift`, `MenuBarRowText.swift`, `MenuBarRowAccessibility.swift`, `MenuBarChipStyle.swift`,
  `MenuBarMoment.swift`, `MenuBarProjectFacts.swift`, `MenuBarTabFacts.swift`, `App/Services/MenuBar/MenuBarSessionSource.swift`,
  `App/ViewModels/Window/Workspace/WorkspaceRegistry+MenuBarSessions.swift`, `TerminalTab.agentStateSince` / `agentSeenSince` /
  `agentFacts` / `lastOutputAt`; the facts: `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel+AgentFacts.swift`,
  `App/Services/Terminal/TerminalAgentFactsFeed.swift` (set on the registry by `AppEnvironment+MenuBarSessions`; its reader is
  ProcessKit's `AgentSessionFactsReader`, and under tests `NoAgentSessionFactsReader`, which answers `nil`); the panel: `App/Views/MenuBar/MenuBarSessionsView.swift`
  (groups, empty state, the list scrolls past `Layout.menuBarListMaxHeight`), `MenuBarSessionList.swift` (the header),
  `MenuBarSessionRowView.swift`, `MenuBarBranchLineLayout.swift`, `MenuBarBranchText.swift`, `MenuBarSessionMark.swift` (the pill's sparkle and working ring), `MenuBarStateChip.swift`, `MenuBarContextBar.swift`,
  `MenuBarSessionsFooter.swift`, `App/Constants/Layout+MenuBar.swift`, `Typography+MenuBar.swift`; the tick:
  `MenuBarStatusItemController` (starts when the panel opens, stops when it closes).
- **Verification hint:** `AppTests/MenuBarSessionsSnapshotTests.swift`, `MenuBarSessionSourceTests.swift` (1–4),
  `MenuBarSessionTextTests.swift` (5); `AppTests/MenuBarSessionRulesTests.swift` (7),
  `MenuBarSessionsSnapshotTests.swift::rowsThatNeedTheUserSortFirstAndKeepTheirTargets`,
  `::theHeaderIsLeftOutWhenItOnlyRepeatsItsRow` (8); `MenuBarBranchPlacementTests.swift` (8b);
  `AgentTitleTests.swift`, `MenuBarModelNameTests.swift`,
  `MenuBarRowTextTests.swift`, `MenuBarChipStyleTests.swift` (chip contrast, light and dark) (9);
  `MenuBarAgentFactsTests.swift` (10); `AppTests/MenuBarStatusItemControllerTests.swift::
  aClickTogglesThePanelAndOpeningRefreshesTheClock`, `::rowsChangingWhileOpenRefitThePanel`; renders
  `AppTests/Snapshots/MenuBarPanelSnapshotTests.swift`
  `s52-panel-{empty,one,mixed,many,screenshot,states}-{medium,extraLarge}-{en,vi}`, light and dark (6, 11).

### FR-TERM-85 · A row click brings Kite to the tab; New AI Session and Open Kite
- **Statement:** Opening the popover shall not activate Kite or take focus from the front app; Esc or a click outside
  closes it and focus stays where it was. One click on a row activates Kite with that project active in its window,
  the window in front, the Terminal tool window shown and the tab selected with the keyboard in it (the notification
  click's path, `TerminalNotificationRouter.open`, FR-TERM-38). The footer's **New AI Session** starts one
  (`newAISession()`) in the active project of the project window that was key last, then brings Kite forward; it is
  disabled with a hint ("Open a project to start an AI session") when no project window is open or its terminal
  cannot open a tab. **Open Kite** brings Kite and a project window forward (FR-PRJ-13). **Keyboard (step 52):** the list
  takes the panel's keyboard when it opens; ↓ and ↑ move the focus between the rows in the order shown (from none, ↓
  goes to the first and ↑ to the last; the ends stay put), the focused row scrolls to the middle of the list,
  and Return or Space opens it as a click does. With macOS keyboard navigation one Tab (⇧Tab) moves by one row
  (`AppTests/MenuBarTabStopTests.swift`). The item with the focus, also a footer item under macOS keyboard navigation,
  shows the hover plate with a whole ring inside the panel (`AppTests/MenuBarFocusRingTests.swift`).
- **Rationale:** Step 51; DECISIONS 2026-11-20 (focus rules).
- **Acceptance:** (1) a row hands its project and tab to the router; (2) New AI Session goes to the front project,
  disabled without one; (3) Open Kite; (4) hosted: no focus steal while opening, Esc and outside click close, one click
  jumps and closes (P2); (5, step 52) ↑↓ targets (pure) and, live, ↑↓ and Return in the panel.
- **Source:** `App/ViewModels/Sessions/MenuBarSessionsViewModel.swift`, `ProjectWindowsModel+FrontProject.swift`,
  `WorkspaceRegistry+MenuBarSessions.swift`; the panel: `App/Services/MenuBar/MenuBarSessionsPanel.swift` (borderless,
  non-activating `NSPanel` that can become key: no activation on open, Esc closes it; DECISIONS 2026-11-20 "Menu bar
  panel"), `AppKitMenuBarStatusItemHost.swift` (closes on a click in another app or when it resigns key; drops its
  content on close), `MenuBarSessionsHostingView.swift` (accepts the first mouse), `MenuBarStatusItemController`
  (`actions`: each closes the panel, then acts).
- **Verification hint:** `AppTests/MenuBarSessionsViewModelTests.swift::aRowClickHandsItsTarget` (1),
  `::newSessionGoesToTheFrontProject` (2, 3), `MenuBarSessionSourceTests.swift::theFrontProjectStartsTheNewSession`
  (2); `AppTests/MenuBarStatusItemControllerTests.swift::aRowClickClosesThePanelThenOpensItsTab`,
  `::escOrAClickOutsideClosesIt`, `MenuBarSessionsWiringTests.swift::thePanelTakesTheKeyboardWithoutActivating`
  (4, on the fake host and the panel); `AppTests/MenuBarRowNavigationTests.swift` (5, pure). Live (LC1): no focus steal
  from another app, outside click, hover, ↑↓ and Return in the panel.

### FR-TERM-86 · A setting shows or hides the menu bar icon
- **Statement:** Settings → General shall have "Show AI sessions in the menu bar" (`AppSettings.menuBarShowsSessions`,
  on by default). While on, Kite asks the rail's poller to run (`ProjectRailActivityPoller.start()`, idempotent) at
  launch, when the setting turns on and each time the popover refreshes, so sessions are detected before any rail
  appears; while on, the probe rounds also read the agent tabs' facts (FR-TERM-84, FR-TERM-89); while off, the icon is
  gone, nothing is started for it and no AI tool file is read for the facts (the tabs drop their facts); only an
  agent tab's session id is still read, alone, until known (G4, FR-TERM-94).
- **Rationale:** Step 51 brief: a switch, on by default.
- **Acceptance:** (1) default on, the value stored and read back; (2) detection asked when shown, not when hidden;
  (3) the Settings row, EN and VI, light and dark (P2); (4, step 52) facts read only while shown.
- **Source:** `App/Settings/AppSettings.swift`, `App/ViewModels/Sessions/MenuBarSessionsViewModel.swift`; the Settings row:
  `App/Views/Settings/MenuBarSessionsSettingsRow.swift` (the AI agents group's last row; it writes the view model's
  `isShown`, the one value the status item follows), strings in `Settings.xcstrings` EN and VI.
- **Verification hint:** `AppTests/MenuBarSessionsViewModelTests.swift::theSettingIsOnByDefaultAndRemembered` (1, 2);
  `AppTests/MenuBarStatusItemControllerTests.swift::theSettingAddsAndRemovesTheItem`,
  `MenuBarSessionsWiringTests.swift::theSettingIsTheViewModelsOneValue`; renders `s51-settings-{en,vi}-{light,dark}`
  (3); `MenuBarSessionsWiringTests.swift::theFactsFeedFollowsTheSetting`,
  `MenuBarAgentFactsTests.swift::nothingIsReadWhileTheMenuBarIsOff` (4).

### FR-TERM-88 · Secure input at the focused terminal's password prompts
- **Statement:** While Settings → Shell → "Secure input at password prompts" (`AppSettings.terminalSecureInputAtPasswordPrompts`,
  on by default) is on, Kite shall turn on macOS Secure Event Input while the focused terminal tab,
  is at a password prompt (its pty's termios has `ECHO` off and `ICANON` on, as ssh, sudo and `read -s` set it), its
  terminal is in the key window and Kite is the active app. It shall turn it off when the prompt ends, the focus
  leaves the tab, the window stops being key, the tab or panel closes, the shell ends, Kite is deactivated or the
  setting is turned off. The pty is read (one `tcgetattr`) only for the focused tab: on a focus change, after its
  output or typing (`Timing.terminalSecretPromptCheckDelay`) and, while at a prompt, every
  `Timing.terminalSecretPromptPollInterval`; never while the setting is off. One app-wide owner
  (`TerminalSecureInputCoordinator`) makes the counted system calls, one `disable` per `enable`. While on, the tab's
  pill shows a lock after its title, with the VoiceOver label "Secure input on" / "Đang bật nhập an toàn" and the
  tooltip "Secure input: other apps can't read or change your typing" (EN/VI).
- **Rationale:** KX-PW: a typing tool's event tap (OpenKey in Vietnamese Telex) changed a typed ssh passphrase
  unseen; Supervisor decision 2026-11-21 (`docs/DECISIONS.md`, KX-SKE), as Terminal.app's Secure Keyboard Entry.
- **Acceptance:** (1) the engine reads a no-echo `read` on a real PTY as a prompt, and the shell's prompt, the line
  after it and a non-canonical no-echo program as none; (2) enable/disable stay balanced over focus, key window, tab
  close, panel close, shell end, app deactivation and the setting; (3) the pty is not read for an unfocused tab or
  with the setting off; (4) setting off: never enabled; (5) the lock and the Settings row render in light and dark,
  EN and VI.
- **Source:** brief KX-SKE; report `docs/slp/reports/KX-SKE.md`; `PTYSecretPrompt`, `SystemSecureEventInput`,
  `TerminalSecureInputCoordinator`, `TerminalTabsViewModel+SecureInput`, `TerminalTabButton`.
- **Verification hint:** `TerminalKitTests/Session/SecretPromptDetectionTests.swift`;
  `AppTests/TerminalSecureInputCoordinatorTests.swift`, `AppTests/TerminalSecureInputTabsTests.swift`;
  `AppTests/Snapshots/TerminalSecureInputSnapshotTests.swift`. Live: ssh with OpenKey in Telex mode (LC1).

### FR-TERM-89 · The menu bar reads an AI session's facts from the tool's local files
- **Statement:** For a terminal tab whose foreground group runs Claude Code or Codex, Kite shall name that process
  (pid, start time from `proc_pidinfo(PROC_PIDTBSDINFO)`, kind by `AgentExecutableRule`; never its arguments) and
  read the session's facts (`AgentSessionFacts`: status and since, model, context used and window, current tool,
  last activity) from the tool's own local files, read-only, off the main actor, with no network:
  - **Claude Code** (`CLAUDE_CONFIG_DIR` from the resolved environment, else `~/.claude`): `sessions/<pid>.json`,
    only `sessionId cwd startedAt status waitingFor statusUpdatedAt`, used only when `startedAt` is within
    `ProcessKitTiming.agentStartTimeTolerance` of the process start (a reused pid gives no facts). Status: `busy` →
    working, `idle`/`shell` → idle, `waiting` → waiting for a permission prompt, input, a dialog or another reason;
    since = `statusUpdatedAt`. The transcript `projects/<cwd with every non-ASCII-alphanumeric UTF-16 unit as
    "-">/<sessionId>.jsonl` (a name over 200 characters, or a missing file, is searched for one level under
    `projects/`; subagent files are never read), its tail only: 256 KiB doubling up to a 4 MiB cap
    (`ProcessKitLimits`) until an assistant usage line is in it, the first partial line dropped, re-read only when
    the file's size or modification date changes. Per line only `type subtype isSidechain timestamp
    isApiErrorMessage message.model message.stop_reason message.usage.{input,cache_creation_input,
    cache_read_input}_tokens` and a content block's `type`, tool `name`, `id` and `tool_use_id`. Context used = the
    three input counts of the last assistant line that is neither `<synthetic>` nor a sidechain; model = its model;
    current tool = the last `tool_use` without a later `tool_result`; an API error that is the last main entry turns
    an idle (or unknown) status into failed. Window = `max_input_tokens` of that model (or its dated id) in the newest
    `cache/model-catalog/*.json`; an unknown model has tokens and no window, nothing guessed.
  - **Codex** (`CODEX_HOME`, else `~/.codex`): the `sessions/YYYY/MM/DD/rollout-*.jsonl` of the date folders from one
    day before to three days after the process start; a candidate's first line (`session_meta`) has the tab's folder
    and a start no earlier than the process start minus the tolerance. Exactly one candidate: its tail gives
    `token_count.info.last_token_usage.total_tokens`, `model_context_window` and `turn_context.model`; none or
    several give no facts. *Amended 2026-11-25 (G4):* the facts also carry the session id (`sessionID`): the pid
    file's `sessionId`, and the `session_meta` payload's `id` when it is ASCII letters, numerals and `-` only
    (FR-TERM-94). Codex has no status (its files do not record approval waits).
  - **Never read:** message text, prompts, thinking, tool inputs and results, `.key` files, `last-prompt`,
    `file-history-*`, api-request blobs, `auth.json`, env, subagent transcripts. **Never logged:** any value read
    (stage and error names and counts only). **Never written:** anything under those folders. A malformed or
    truncated line is skipped, never thrown on; a missing or corrupt pid file gives no facts.
- **Rationale:** S52: the PO asked for context used and real state; DECISIONS 2026-11-21 "Menu bar reads AI session
  files" (D1–D4).
- **Acceptance:** (1) each Claude state from its pid file, the waiting reasons, failed after an API error; (2) context,
  model and window, an unknown model without a window, synthetic and sidechain lines skipped, a truncated last line
  skipped; (3) a reused pid, a missing or corrupt pid file give nothing; (4) the long-cwd search; (5) a 20 MB file:
  the facts come from the tail and the cap holds; (6) an unchanged file is not read again; (7) Codex: one match,
  ambiguous, none; (8) the decoders declare no content field and a marker in every content field never reaches the
  facts or the log; (9) the engine names the agent process of a real pty.
- **Source:** CoreKit `AgentProcessIdentity.swift`, `AgentProcessReporting.swift`, `AgentSessionFacts*.swift`,
  `AgentSessionStatus.swift`, `AgentWaitReason.swift`, `AgentContextUsage.swift`, `ForegroundProcessInspecting.swift`
  (`agentProcess`, default `nil`); TerminalKit `LibprocForegroundProcessInspector+AgentProcess.swift`,
  `Session/KiteTerminalSession+AgentProcess.swift`; ProcessKit
  `AgentSessions/AgentSessionFactsReader*.swift` and its decoders (`ClaudePidRecord`, `ClaudeTranscript*`,
  `ClaudeContentBlock*`, `ClaudeModelCatalog`, `CodexRollout*`, `CodexToken*`), `JSONLinesTailReader.swift`,
  `AgentConfigDirectories.swift`; limits in `ProcessKitLimits`, the tolerance in `ProcessKitTiming`.
- **Verification hint:** `Packages/ProcessKit/Tests/ProcessKitTests/AgentSessions/ClaudeSessionFactsTests.swift` (1–3),
  `ClaudeTranscriptTailTests.swift` (4–6), `CodexSessionFactsTests.swift` (7), `AgentSessionFactsGuardTests.swift`
  (8), `AgentSessionFactsPartsTests.swift` (encoding, mapping, times, catalog ids);
  `Packages/TerminalKit/Tests/TerminalKitTests/AgentProcessSessionTests.swift`, `LibprocAgentProcessTests.swift` (9).
  Live (LC1): a real Claude Code and Codex session.

### FR-TERM-90 · Agent tổng without a hub folder uses `Documents/Kite Hub`, no picker
- **Statement:** Window → Coordinator, its shortcut and the rail's top tile shall use the stored hub folder
  (`AppSettings.aiCoordinatorFolder`) when it has the hub marker (`.claude/skills/agent-tong/SKILL.md`) or has neither
  the marker nor `CLAUDE.md`. Otherwise (none stored, the folder is gone, or it is a project: its own `CLAUDE.md`, no
  marker) Kite opens no picker and asks nothing: it takes the first of `Kite Hub`, `Kite Hub 2` … (at most
  `Limits.coordinatorDefaultHubFolders`) in the user's Documents folder (from `FileManager`) that is a hub, a folder
  without `CLAUDE.md`, or free (then created); a project or a file of that name is skipped and never written into. A
  hub without `CLAUDE.md` gets the bundled template, create-only (an existing file, edited or not, is kept). Only after
  that and a successful open is the folder stored and the coordinator started. A stored folder that was replaced (a
  project, left untouched, or a folder that is gone) is named once in the hub window's banner (EN, VI), not an alert.
  A folder that cannot be created, or no free name, shows the readable error and stores nothing. Settings → General →
  Choose… still picks another folder and still turns down a project. In the hub's project the trigger takes the first
  that exists: the coordinator's tab while Claude Code runs in it; another tab in which Claude Code (not Codex) runs in
  the hub folder itself, however it was started, asked at the trigger (the tab in use, else the most recently used),
  which becomes the project's one coordinator tab, also after a relaunch; the coordinator's tab, where the line is typed
  when its shell is idle; a new tab. Nothing is typed into a running session, and a session in a hub folder used before
  is neither ended nor focused. The tile's state is that of the stored hub folder's coordinator tab.
- **Rationale:** PO 2026-11-21: when the click finds no hub folder set, create a default folder and write the
  template files into it (DECISIONS 2026-11-21). PO 2026-12-08: the icon started a second session in a changed hub
  (ADR 2026-12-08-coordinator-icon-finds-the-running-session).
- **Acceptance:** (1) nothing stored: `Kite Hub` created, every template file written, stored, coordinator started;
  (2) an existing default hub is reused byte for byte; (3) a project named `Kite Hub` is untouched and `Kite Hub 2` is
  used; (4) a stored folder that is gone falls back to the default; (5) a stored project is untouched, the default is
  used, one notice; (6) a template file the user edited is not overwritten; (7) a create failure shows the error and
  stores nothing; (8) the notice in the hub window, EN and VI, in the running app; (9) the order above, with the hub
  folder changed while the old session runs, a subfolder, Codex, two triggers at once, a relaunch, and a session that
  ends during the search; (10) the tile follows the stored hub folder.
- **Source:** brief S53; `App/Services/Coordinator/CoordinatorLauncher.swift`, `App/Services/Coordinator/CoordinatorDefaultHubLocator.swift`,
  `App/Models/Coordinator/CoordinatorHubNotice.swift`, `App/Models/Coordinator/CoordinatorHub.swift`, `App/Constants/Limits+Coordinator.swift`,
  `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel+CoordinatorSearch.swift`, `App/ViewModels/Window/Workspace/WorkspaceRegistry+Coordinator.swift`.
- **Verification hint:** `AppTests/CoordinatorDefaultHubTests.swift` (all, temporary folders: 1–7);
  `AppTests/CoordinatorLauncherTests.swift` (all); `AppTests/TerminalCoordinatorSearchTests.swift` (9);
  `AppTests/WorkspaceRegistryTests.swift` and `AppTests/CoordinatorIntroViewModelTests.swift` (10); step files
  `scripts/live-check/audit3/steps/hubicon` (9, 10); live check of (8) pending.

### FR-TERM-91 · The sessions board lists every AI session of every open project
- **Statement:** Window → AI Sessions (⌃⌥⌘S, both presets) shall open a card over the key project window (closed by
  the same key, Esc or a click outside) listing every terminal tab that runs Claude Code or Codex in every open project,
  flat, with no project groups: every row that needs the user (Needs you, Error) first, then the rest, each part in
  the menu bar's order (rail and tab order; ADR 2026-12-06-board-flat-waiting-order). Each row shows the agent's
  mark, the tab's name, the state chip (Working, Needs you, Idle, Error) and the wait reason when known, the context
  ("62% · 124k/200k", or tokens only) when known, the model's short name and the running tool, the project with its
  branch (none for a folder that is not a repository), the time of the last activity and a Review button that is
  always visible. ↑/↓ select a row; a click or ↩ closes the card and jumps to that tab in its window, its terminal
  focused. The card takes the keyboard only when the user opens it and gives it back when it closes; the board
  updating never moves the keyboard. The list is as tall as the window allows and then scrolls, its faded edges
  showing that it does; the selected row stays in view. With no AI session it says so. Every key the card takes is
  shown in its footer. VoiceOver reads each row as one label (agent, name, state and reason, time, context, model,
  activity, branch) and Review as its own button and as the row's action. EN and VI.
- **Rationale:** ADE roadmap G3 (Supervisor, PO full authority 2026-11-24); DECISIONS 2026-11-25 "the sessions board is
  an overlay card".
- **Acceptance:** (1) the rows equal the menu bar's, every waiting row first and no row that does not wait between
  two waiting rows, each part in the menu bar's order, while the menu bar keeps its groups; (2) ↑/↓ move the selection and stop at the ends;
  (3) ↩ and a click jump to the tab in another window with its terminal focused; (4) Esc closes and the terminal gets
  the keyboard back; (5) updates never move the keyboard; (6) click to focus within `clickToFocusBudget`; (7) the
  renders (Medium light, Extra Large dark, empty); (8) a live check in the running app with real agents.
- **Source:** brief G3-B; `App/Views/Sessions/`, `App/ViewModels/Sessions/SessionsBoardCardViewModel.swift`,
  `App/ViewModels/Sessions/SessionsBoardViewModel.swift`, `App/Commands/SessionsBoardCommands.swift`.
- **Verification hint:** `AppTests/SessionsBoardHostedTests.swift`, `AppTests/SessionsBoardCardViewModelTests.swift`,
  `AppTests/SessionsBoardViewModelTests.swift`, `AppTests/SessionsBoardOrderTests.swift`,
  `AppTests/SessionsBoardShortcutTests.swift`, `AppTests/Snapshots/SessionsBoardSnapshotTests.swift`; live check of
  (8) pending.

### FR-TERM-92 · Next Session That Needs You jumps to the waiting sessions, oldest first
- **Statement:** Window → Next Session That Needs You (⌃⌥⌘N, both presets) shall jump to the next AI session that needs
  the user (Needs you or Error) across every open project and window, the one waiting longest first, its terminal
  focused; pressed again it goes to the next and wraps. It works from any project window, also with a terminal
  focused (the terminal declines the key). While nothing waits it is disabled and its title says "No Session Needs
  You" (EN, VI).
- **Rationale:** ADE roadmap G3.
- **Acceptance:** (1) oldest first, cycling and wrapping across two windows; (2) the key in both presets, no conflict,
  not reserved; (3) a focused terminal declines it and gets no bytes; (4) disabled with its reason when nothing waits;
  (5) a live check with real waiting agents.
- **Source:** brief G3-B; `App/Commands/SessionsBoardCommands.swift`, `App/Models/Sessions/SessionsNeedsYouOrder.swift`.
- **Verification hint:** `AppTests/SessionsBoardHostedTests.swift::nextNeedingYouCyclesOldestFirstAcrossTheTwoWindows`,
  `AppTests/SessionsNeedsYouOrderTests.swift`, `AppTests/SessionsBoardShortcutTests.swift`; live check of (5) pending.

### FR-TERM-93 · Review from the sessions board
- **Statement:** A board row's Review button, or ⌘↩ on the selected row, shall close the card, give the keyboard back,
  bring the row's window forward with its project active and the tab selected, and open G2's session changes for that
  tab (FR-GIT-25). A row that cannot be reviewed shows Review disabled, and the card says why under the list for the
  selected row ("Can’t review: …", EN, VI), never only in a tooltip; the footer offers ⌘↩ only when it acts.
- **Rationale:** ADE roadmap G3.
- **Acceptance:** (1) ⌘↩ reviews the selected row and closes the card; (2) the routed review selects the tab first and
  shows its session; (3) a row that cannot be reviewed does nothing and shows its reason; (4) a live check with a real
  agent edit.
- **Source:** brief G3-B; `App/ViewModels/Sessions/SessionsBoardCardViewModel+Actions.swift`,
  `App/Services/Terminal/TerminalNotificationRouter.swift`.
- **Verification hint:** `AppTests/SessionsBoardHostedTests.swift::commandReturnReviewsTheSelectedRowAndClosesTheCard`,
  `AppTests/SessionsBoardCardViewModelTests.swift::reviewActsOnlyOnAReviewableRow`,
  `AppTests/SessionsBoardRoutingTests.swift`; live check of (4) pending.

### FR-TERM-94 · A restored tab that ran an AI agent offers Resume
- **Statement:** Each terminal tab shall remember the AI session running in it: the agent's kind from the probe rounds
  (`TerminalAgentKind`) and, when the tool's own files name it (FR-TERM-89: Claude Code's pid file `sessionId`,
  Codex's `session_meta` id; only an id of ASCII letters, numerals and `-`), its session id, written with the tab's
  record (`TerminalTabRecord.agentKind`, `agentSessionID`, record version 4; versions 1 to 3 still restore, with
  nothing to resume). When the agent ends, the record forgets it. A restored tab whose record names one shall show a
  slim offer under its terminal in the exit bar's look (32 pt, the agent's mark, "Claude Code was running in this tab
  when Kite quit." / Codex, a **Resume** button whose title grows with the text size like the exit bar's Restart
  (`BarButtonStyle`), and a grey "×", EN and VI): nothing is typed or started on its
  own, and the offer never takes the keyboard. Resume types `claude --resume <id>` or `codex resume <id>`
  (`AgentResumeLine`), the id only when it has a UUID's form and then through `ShellWord`; a missing or invalid id
  types the tool's picker (`claude --resume`, `codex resume`). The line is typed as the coordinator's is
  (`typeAgentLine`): only while the shell itself is in the foreground, after the tool is found in the login shell
  (not found: New AI Session's notice), and a busy shell types nothing and says so. The session takes a fresh G2
  baseline (FR-GIT-21); a G2 baseline is never restored. The offer goes once Resume typed its line, on "×", or when
  an agent is seen in the tab; it hides while the shell has exited (the exit bar shows) and comes back after Restart;
  an offer not taken is offered again at the next launch. While the facts are not wanted (the menu bar icon off, no
  board), an agent tab whose id is not known yet gets the id alone in the same probe round
  (`AgentSessionFactsReading.sessionID`: the pid file, or the matching rollout's first line; no transcript or tail),
  until it is known; a tab without an agent is never asked.
- **Rationale:** ADE roadmap G4 (Supervisor brief, PO full authority 2026-11-24): the next morning the agents come back,
  not empty shells.
- **Acceptance:** (1) the record round trip, an old record and an unknown kind decode; (2) the typed line per agent;
  (3) a missing or invalid id types the picker; (4) the visibility rules (shown, Resume, ×, an agent seen, an exited
  shell, a tab that ran nothing), and the id read alone with the menu bar icon off and no board; (5) a busy shell and
  a missing tool type nothing and say so, a second click types once; (6) the offer does not take the keyboard, and one
  click on Resume or × keeps it in the terminal; (7) renders Medium light and Extra Large dark; (8) a live check: quit
  and relaunch with a real Claude Code and Codex tab.
- **Source:** brief G4; `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel+Resume.swift`, `+AgentLine.swift`, `+Restore.swift`,
  `App/Models/Terminal/TerminalAgentResume.swift`, `TerminalTabRecord.swift`, `App/Views/Terminal/TerminalResumeBarView.swift`; CoreKit
  `AgentResumeLine.swift`, `AgentSessionFacts.sessionID`; ProcessKit `AgentSessionFactsReader+Claude.swift`,
  `+Codex.swift`, `CodexSessionMeta.swift`.
- **Verification hint:** `AppTests/TerminalTabRecordResumeTests.swift` (1), `Packages/CoreKit/Tests/CoreKitTests/
  AgentResumeLineTests.swift` (2, 3), `AppTests/TerminalResumeTests.swift` (2 to 5),
  `AppTests/TerminalResumeBarHostedTests.swift` (6), `AppTests/Snapshots/TerminalResumeSnapshotTests.swift` (7),
  `ClaudeSessionFactsTests.swift`, `CodexSessionFactsTests.swift` (the ids); live check of (8) pending.

### FR-TERM-95 · Resume AI Session… types the agent's session picker
- **Statement:** File → Resume AI Session… (⌃⌥⌘T, both presets, also in Settings → Keymap) shall type the agent's
  session picker (`claude --resume` or `codex resume`) in the selected tab: the agent its Resume offer names, else the
  last-used agent (Custom counts as Claude Code), never an id. It goes through the same check as Resume (FR-TERM-94)
  and is disabled while the selected tab has no running shell or an agent runs or starts there.
- **Rationale:** ADE roadmap G4: pick any earlier session, not only the one the tab ran.
- **Acceptance:** (1) the key in both presets, no conflict, not reserved, one menu item right after New AI Session,
  disabled without a project window, titles EN and VI; (2) the picker of the last-used agent and of the offered
  agent; (3) disabled while an agent runs and without a shell.
- **Source:** brief G4; `App/Commands/TerminalCommands.swift`, `App/Shortcuts/ShortcutRegistry.swift`,
  `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel+Resume.swift`.
- **Verification hint:** `AppTests/ResumeAISessionShortcutTests.swift` (1), `AppTests/TerminalResumeTests.swift` (2, 3),
  `AppTests/KeymapPresetTableTests.swift`.

### FR-TERM-96 · New AI Session in New Worktree…
- **Statement:** File → New AI Session in New Worktree… (⌃⇧⌘T, both presets, one item right after New AI Session)
  shall ask for a branch name in a sheet: prefilled with a free suggestion, its text selected; the first rule problem
  shown as text with a labelled warning glyph and Create disabled; the folder line shows the folder that will really
  be made (the slug) and is hidden for an invalid name; the field follows the text size; Cancel and Create are
  exposed to accessibility. Create runs FR-GIT-26's add, then opens the worktree as a project where the router puts
  it and starts an AI tab there through `startAISession` (G2 baseline, G3 board). Git errors stay in the sheet; a base
  that was not recorded opens the worktree with a notice. Disabled without a project, with the reason; a submodule is
  refused.
- **Rationale:** ADE roadmap G5: several agents on one repo without stepping on each other.
- **Acceptance:** (1) key, menu place, titles EN and VI; (2) the sheet's validation and folder line; (3) the launch
  (at once, or when the workspace is made; only the latest request waits); (4) the notice; (5) keyboard: Esc gives
  focus back, Return creates, the new tab in another window steals no focus, no eaten click, Create shows progress
  within the budget; (6) the real-git story: create, then remove.
- **Source:** brief G5; `App/Services/Git/WorktreeSessionLauncher.swift`, `App/ViewModels/Git/WorktreeNamePromptViewModel.swift`,
  `App/Views/Git/Worktrees/WorktreeNameSheet.swift`.
- **Verification hint:** `WorktreeCommandTests`, `WorktreeNamePromptTests`, `WorktreeSessionLauncherTests`,
  `WorktreeSheetHostedTests`, `WorktreeSheetLookTests`, `WorktreeStoryTests`, `KeymapPresetTableTests`.

### FR-TERM-97 · An AI session row shows its context over time and warns near the window
- **Statement:** Each probe round that reads an agent tab's facts (FR-TERM-89) shall also sample its context in use,
  in memory only (`AgentContextSampler`, on the terminal panel's injected clock): at most one sample per
  `Timing.agentContextSampleInterval`, an unchanged value not again, at most `Limits.agentContextSampleCap` samples
  (the oldest dropped), only with a known and trusted window (FR-TERM-84: a window smaller than the tokens in use is
  not). Another terminal session or agent process (pid and start time; a session resumed after a relaunch, FR-TERM-94)
  starts a fresh series; a tab whose agent ended forgets it; while the facts are not read the series is kept. The
  session row in the menu bar and on the sessions board (FR-TERM-91) shall show, after its context bar, a sparkline of
  the samples ending at the current value (fixed scale: no context at the bottom, the full window at the top; at least
  `Limits.agentContextSparklineMinPoints` points), and from `Limits.agentContextNearWindowFraction` of the window a
  warning: a triangle glyph and "Context nearly full" (VI "Ngữ cảnh sắp đầy") in the bar's level colour, never colour
  alone.
  VoiceOver reads "context nearly full" in the row's label. When the usage or its window is unknown the row shows
  neither, never a zero. No money or cost is shown anywhere. Light and dark; EN and VI.
- **Rationale:** ADE roadmap G6: know when to `/compact` or restart before quality drops; no price table (it would be
  hardcoded and stale).
- **Acceptance:** (1) the sampler on a fake clock: interval, de-duplication, cap, unknown usage, a fresh series per
  session and resume, reset; (2) the probe rounds feed it and forget it when the agent ends; (3) the row's points end
  at the current value, too few points draw nothing, unknown usage shows nothing; (4) the warning from the named
  threshold, its text and VoiceOver part EN and VI; (5) the renders of the board (Medium light, Extra Large dark);
  (6) a live check with a long real session that nears its window.
- **Source:** brief G6; `App/Models/Sessions/AgentContextSampler.swift`, `App/Models/MenuBar/MenuBarSessionRules.swift`,
  `App/Views/MenuBar/MenuBarContextSparkline.swift`, `App/Views/MenuBar/MenuBarNearWindowLabel.swift`.
- **Verification hint:** `AppTests/AgentContextSamplerTests.swift`, `AppTests/MenuBarContextHistoryTests.swift`,
  `AppTests/MenuBarAgentFactsTests.swift::roundsSampleTheContextOverTimeAndANewAgentStartsOver`,
  `AppTests/Snapshots/SessionsBoardSnapshotTests.swift`; live check of (6) pending.

### FR-TERM-98 · Send to Coordinator… hands an agent tab to the coordinator
- **Statement:** "Send to Coordinator…" in a terminal tab's context menu, a sessions board row's context menu
  (FR-TERM-91; the card closes first and the row's window comes forward) and File → Send to Coordinator… (FR-TERM-99)
  shall open a sheet in the window of the tab's project, only on that explicit trigger. The sheet shows the exact line
  Kite will type into the coordinator's prompt, an optional note field (it has the keyboard), the handoff file's path
  and its whole text as it will be written, and says that Kite does not press Return. Esc or Cancel closes it and
  writes nothing. "Save and Type Line" (an explicit click; no key) writes the file, never over an existing one, as
  `<hub>/handoffs/<UTC time>-<project slug>[-n].md` (the hub: `AppSettings.aiCoordinatorFolder`, when it is the hub or
  may become it); then it opens or focuses the coordinator through Window → Coordinator's path (FR-TERM-90; the
  shell-ready and tool check of `runAISession`; a session already running in the hub folder is taken, whoever started
  it), and once Claude Code runs in the coordinator's tab, types the line
  `Read the handoff file <path> and take over that task.` (EN or VI; the path through `ShellWord`) as a paste, **without
  Return**. The file holds facts Kite already has, and nothing else: the project path, the branch, the agent, the resume
  id (FR-TERM-94, only a UUID), the state and the waiting reason, the context percentage when known, the session's
  changed files (FR-GIT-21, capped at `Limits.hubHandoffListedFiles`) when it has a baseline, and the note; every path a
  JSON string. Never terminal output, message text, environment variables or file contents. A hub folder that is gone
  or is a project, a file that appeared meanwhile, a write error, and a line not typed within
  `Timing.hubHandoffAgentWait` are each shown in a banner; the file stays where it was written.
- **Rationale:** ADE roadmap G9: pass finished or delegated work to agent tổng without copy and paste; writing into
  another session's prompt must be an explicit click, shown first.
- **Acceptance:** (1) the file's text: fixed fields, unknown ones left out, names with spaces, unicode, quotes and
  newlines, the cap, the note; (2) unique, sortable, slugged names; never an overwrite, also of a dangling link;
  (3) the typed line EN and VI, a path Kite cannot type gives none; (4) the view model: the sheet fixes the file and the
  line, Cancel writes nothing, Send writes once, opens the coordinator and types the line, each error in a banner;
  (5) the line only at Claude Code's prompt in the coordinator tab, as a paste, and the wait; (6) the sheet in a real
  window: buttons found by accessibility, Esc and Cancel write nothing and give the keyboard back, one click on Save,
  no sheet without a trigger, trigger to sheet within the budget; (7) the renders (Medium light, Extra Large dark);
  (8) a live round trip with a real hub and a real coordinator session.
- **Source:** brief G9; `App/ViewModels/Coordinator/HubHandoffViewModel.swift`, `App/Models/Coordinator/Handoff/HubHandoffDocument.swift`,
  `App/Models/Coordinator/Handoff/HubHandoffFileName.swift`, `App/Models/Coordinator/Handoff/HubHandoffPointer.swift`,
  `App/Services/Coordinator/FileManagerHubHandoffWriter.swift`, `App/Views/Coordinator/HubHandoffSheet.swift`,
  `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel+Coordinator.swift`.
- **Verification hint:** `AppTests/HubHandoffDocumentTests.swift` (1), `HubHandoffFileNameTests.swift` and
  `FileManagerHubHandoffWriterTests.swift` (2), `HubHandoffPointerTests.swift` (3), `HubHandoffViewModelTests.swift`
  (4), `HubHandoffPointerTypingTests.swift` (5), `HubHandoffSheetHostedTests.swift` (6),
  `Snapshots/HubHandoffSnapshotTests.swift` (7); live check of (8) pending.

### FR-TERM-99 · File → Send to Coordinator… and why it is disabled
- **Statement:** File → Send to Coordinator… (⌃⌥⌘H, both presets, right after Resume AI Session…, also in Settings →
  Keymap) shall act on the key window's selected tab. It and both context menu items are disabled, with the reason,
  when no hub folder is set (the text points to Settings → General and Window → Coordinator), when the hub folder's
  path cannot be typed, when no AI agent runs in the tab, or when the tab is the coordinator's own. The menu item gives
  the reason as its help; the context menus show it as visible text under the item (no hover). The reason follows the
  stored folder when Window → Coordinator or Settings stores one.
- **Rationale:** ADE roadmap G9; brief: "When no hub folder is set, disable the command and give the reason."
- **Acceptance:** (1) the key in both presets, no conflict, not reserved, one menu item after Resume AI Session…,
  disabled without a project window, titles EN and VI; (2) the reasons in order and their texts EN and VI; (3) the
  reasons follow the tab and the stored folder.
- **Source:** brief G9; `App/Commands/TerminalCommands.swift`, `App/Models/Coordinator/Handoff/HubHandoffUnavailableReason.swift`,
  `App/Views/Coordinator/HubHandoffMenuItems.swift`.
- **Verification hint:** `AppTests/SendToCoordinatorShortcutTests.swift` (1), `HubHandoffPointerTests.swift`
  (`theReasonsInOrder`, `everyReasonHasText`; 2), `HubHandoffViewModelTests.swift::theReasonsFollowTheTabAndTheStoredFolder`
  (3), `KeymapPresetTableTests.swift`.

### FR-TERM-100 · An image path printed in the terminal opens in Kite's image viewer
- **Statement:** A click on a printed path to an image the viewer decodes (png, jpg/jpeg, gif, heic,
  tif/tiff, bmp, webp, ico), and the context menu's Open Image on it, shall show the image in a viewer pane over the
  trailing side of the terminal panel, with the image preview's fit, zoom and pixel size; the menu's Quick Look shall
  show it in the system Quick Look panel. This holds inside or outside the project, with the editor area hidden or the
  terminal maximized, for absolute, `~/` and relative paths (shell folder, then project root), paths in quotes or
  backticks, followed by `:`, `)` or `.`, soft-wrapped, and paths with spaces (quoted, or unquoted when the joined
  reading names an existing file). The click is a plain click (left button, no modifier, released on the pressed
  cell, no drag) on a path whose file was found, while Settings → Shell → "Open image paths with a single click" is on
  (default; `terminal.opensImagePathsOnClick`), also while the program reports the mouse (the click is then not sent to
  it); ⌘-click always works, and with the setting off only ⌘-click does. Other links and file paths keep ⌘-click
  (folder paths: FR-TERM-107). A drag from the path selects and opens nothing (while the program reports the mouse,
  the drag is sent to it whole since FOLDERLINK); a double or triple click still selects. Hovering a found image path
  underlines it with the pointing hand (without ⌘ while the setting is on; no tooltip without ⌘); the underline
  appears once the file is found. A missing, unreadable, too
  large or non-image file shows a readable message, never a blank pane. Nothing opens without the user's click or key;
  the viewer takes the keyboard when opened and gives it back to the terminal on Esc or Close; decoding runs off the
  main actor within `Limits.previewImages`.
- **Rationale:** PO 2026-11-25: images an agent makes for review could only be seen through Finder. ADR "G11: an
  image path printed in the terminal opens in an image viewer pane over the terminal".
- **Acceptance:** (1) detection of every step 1 case, and no URL, `a.png:12`, `a.png.bak` or non-image; (2) ⌘-click
  of each case asks to view the right file, a missing one says so, a joined guess on its folder part
  does nothing; (3) the hover underline only once the file exists, under the whole spaced path; (4) the context menu's
  Open Image and Quick Look on an image path only; (5) resolution of `~/`, relative, symlinked and missing paths;
  (6) the viewer's messages EN and VI; (7) in a real window: nothing before the request, the image within the budget,
  the terminal keeps its size, Esc gives the keyboard back; (8) renders light Medium and dark Extra Large;
  (9) a live check with a real agent session; (10) IMAGECLICK: a plain click on a found image path opens it, also with mouse reporting on (nothing written to the program), and does nothing on other text, another
  path or a missing image, after a drag, or with the setting off (⌘-click still opens); the hover without ⌘ underlines
  only a found image path; a double click still selects; the setting's key, default and strings EN and VI.
- **Source:** brief G11, brief IMAGECLICK (ADR 2026-12-01 "image paths open on a plain click");
  `Packages/TerminalKit/Sources/TerminalCore/Links/TerminalImagePathDetector*.swift`,
  `Packages/TerminalKit/Sources/TerminalKit/Images/`, `App/ViewModels/Terminal/TerminalImageViewerViewModel.swift`,
  `App/ViewModels/Window/Workspace/WorkspaceViewModel+TerminalImages.swift`, `App/Views/Terminal/ImageViewer/TerminalImageViewer*.swift`.
- **Verification hint:** `TerminalCoreTests/Links/ImagePathDetectorTests.swift` (1); `TerminalKitTests/Links/ImagePathClickTests.swift`
  (2–4); `TerminalKitTests/Links/ImagePathResolverTests.swift` (5); `AppTests/TerminalImageViewerViewModelTests.swift`
  (6); `AppTests/TerminalImageViewerHostedTests.swift` (7); `AppTests/Snapshots/TerminalImageViewerSnapshotTests.swift` (8);
  `TerminalKitTests/Links/ImagePathPlainClickTests.swift`, `AppTests/TerminalBehaviorSettingsTests.swift` (10).

### FR-TERM-101 · The viewer steps through the images a tab printed and reloads a changed file
- **Statement:** With the viewer open on an image a tab printed, ← and → (and the header's Previous and Next) shall
  step through the existing images that tab printed, in the order they were printed, each once at its last printing
  (the newest 500), and the header shall show the file name and its place ("2 of 5"). While the viewer is open the
  shown file shall be checked every `Timing.terminalImageReloadInterval` and decoded again when it changed on disk,
  or when a missing file appeared.
- **Rationale:** brief G11 ("several images printed together", "agents re-render the same path").
- **Acceptance:** (1) the tab's images in print order, each once, the newest kept; (2) stepping stops at both ends
  and the list arrives without a reload; (3) a changed fingerprint reloads, an unchanged one does not, a missing file
  shows once written; (4) the position text EN and VI.
- **Source:** brief G11; `App/ViewModels/Terminal/TerminalImageViewerViewModel.swift`,
  `Packages/TerminalKit/Sources/TerminalKit/Images/TerminalPrintedImages.swift`.
- **Verification hint:** `TerminalKitTests/Links/ImagePathResolverTests.swift` (`printedImagesInOrderEachOnceAtItsLastPrinting`,
  `printedImagesKeepTheNewest`; 1); `AppTests/TerminalImageViewerViewModelTests.swift` (2–4);
  `AppTests/WorkspaceTerminalImageTests.swift::aClickOpensTheViewerThenTakesTheTabsImagesInPrintOrder` (1).

### FR-TERM-102 · Open Last Image in Terminal Output
- **Statement:** View → Open Last Image in Terminal Output (⌥⌘I in both presets, also in Settings → Keymap) shall open
  the newest existing image the focused terminal tab printed in the viewer, or the viewer's "no image" message when it
  printed none. It is a `.terminal` key: disabled, and the key left alone, without a focused terminal.
- **Rationale:** brief G11.
- **Acceptance:** (1) the key in both presets, no conflict, not reserved, one menu item, disabled without a focused
  terminal, titles EN and VI; (2) the newest image, the message without one, nothing without a focused terminal.
- **Source:** brief G11; `App/Commands/TerminalBlockCommands.swift`, `App/Shortcuts/ShortcutRegistry.swift`.
- **Verification hint:** `AppTests/OpenLastTerminalImageShortcutTests.swift` (1);
  `AppTests/WorkspaceTerminalImageTests.swift::openLastImageNeedsAFocusedTerminalAndShowsItsNewestImage` (2);
  `AppTests/KeymapPresetTableTests.swift`.

### FR-TERM-103 · Agent turns are marked where the user submits a prompt to an agent
- **Statement:** On Kite's engine, each ↩ the user presses in a tab while Claude Code or Codex runs in its foreground
  on the normal screen shall mark one agent turn: the topmost row the agent prints on within
  `TerminalKitTiming.agentTurnWindow` (1.5 s) after the key, which is where both agents echo the submitted prompt
  (Claude Code above its live area, Codex in the history above its viewport), never the agent's input box. No turn is
  taken for a key that does not submit the line (⇧↩, ⌥↩ as Meta, ⌃J, ↩ while an input method composes, a paste), for
  ↩ at the shell's own prompt (the shell has the foreground; that is a command block, FR-TERM-22), for ↩ to any other
  program, or on the alternate screen. A turn is a row mark: it moves with its row, enters the scrollback with it,
  leaves with it when the scrollback is trimmed, and survives a resize and reflow; ED 2 / ED 3, Clear Terminal and
  RIS drop what they clear. Turns are not restored with the output of a restored tab (the restored text carries no
  marks, like prompt marks).
- **Rationale:** ADE roadmap G7: find "what I asked / where the answer starts" in long agent transcripts.
- **Acceptance:** (1) the rule: only CR (or CR LF) submits, only on the normal screen, only with a program other than
  the shell in the foreground at the key, kept only when that program is an agent; (2) the mark goes on the topmost
  row printed in the window, on both agents' byte shapes; (3) trim, reflow, alternate screen, full repaint, Clear
  Terminal and RIS as stated; (4) through a real session and PTY, ↩ at the prompt arms nothing, ↩ to the foreground
  program arms a turn that an agent keeps and any other program cancels; (5) a live check with real Claude Code
  (classic mode) and Codex sessions.
- **Source:** `docs/slp/plans/ADE-roadmap.md` G7; `docs/decisions/2026-11/2026-11-26-g7-agent-turns-are-row-marks-at-the-echoed-prompt.md`;
  `Packages/TerminalKit/Sources/TerminalCore/Shell/TerminalAgentTurnRule.swift`,
  `Packages/TerminalKit/Sources/TerminalCore/Host/TerminalScreen+AgentTurns.swift`,
  `Packages/TerminalKit/Sources/TerminalKit/Turns/KiteTerminalSession+AgentTurns.swift`.
- **Verification hint:** `TerminalCoreTests/Shell/TerminalAgentTurnRuleTests.swift` (1);
  `TerminalKitTests/AgentFixtures/AgentTurnFixtureTests.swift` (2); `TerminalCoreTests/Shell/TerminalAgentTurnScreenTests.swift`
  (3); `TerminalKitTests/Session/KiteSessionAgentTurnTests.swift`, `TerminalKitTests/Input/GridAgentTurnKeyTests.swift` (4).

### FR-TERM-104 · Previous / Next Agent Turn
- **Statement:** View → Previous Agent Turn (⌥⌘↑) and Next Agent Turn (⌥⌘↓), in both presets and in Settings → Keymap,
  shall scroll the focused terminal so the previous / next turn (FR-TERM-103) is its top row, or on screen when the
  view is clamped at the live bottom, and show which row it is: the row is tinted with the system accent colour for
  `TerminalKitTiming.agentTurnCueHold`, then fades out (at once with Reduce
  Motion); the cue follows its row while shown and needs no hover. A jump right after a jump steps from the turn it
  landed on. Nothing is sent to the program and the keyboard focus stays in the terminal. They are `.terminal` keys:
  disabled without a focused terminal.
- **Rationale:** ADE roadmap G7.
- **Acceptance:** (1) the keys in both presets, no conflict, not reserved, two View items beside Previous / Next Prompt,
  titles and help tags EN and VI; (2) the lookup: from the view, chained after a jump, none that way; (3) on the real
  view: the view moves, the cue shows on the row and leaves with it, the focus stays, nothing is sent; (4) hosted: the
  key through the main menu moves the view within `keyToScrollBudget` (250 ms: menu dispatch included) and the jump itself within one frame
  (16 ms); (5) the cue renders in light and dark.
- **Source:** brief G7; `App/Commands/TerminalBlockCommands.swift`, `App/Shortcuts/ShortcutRegistry+AgentTurns.swift`,
  `Packages/TerminalKit/Sources/TerminalKit/Turns/TerminalGridView+AgentTurns.swift`,
  `Packages/TerminalKit/Sources/TerminalKit/Turns/TerminalTurnCueView.swift`.
- **Verification hint:** `AppTests/TerminalAgentTurnCommandTests.swift` (1), `AppTests/KeymapMenuLiveTests+TerminalBlocks.swift`
  (the keys reach their items, never the program); `TerminalCoreTests/Shell/TerminalAgentTurnRuleTests.swift` (2);
  `TerminalKitTests/AgentFixtures/AgentTurnFixtureTests.swift::previousAndNextMoveTheViewShowTheCueAndKeepTheFocus` (3);
  `AppTests/TerminalAgentTurnJumpHostedTests.swift` (4); `AppTests/Snapshots/TerminalAgentTurnCueSnapshotTests.swift` (5).

### FR-TERM-105 · The menu bar shows the AI accounts' usage
- **Statement:** While the menu bar icon is shown (FR-TERM-86), Kite shall show beside it the highest current 5-hour usage
  percentage of Claude Code and Codex, bold from `Limits.accountUsageNearPercent`, with "~" when the last
  API response that gave it is older than `Timing.accountUsageStaleAfter`, dimmed while a session needs the user, and nothing without data. Near a weekly limit the
  item shall show that percentage named as the week ("Week 92%"), in place of a 5-hour number that is not near its limit
  and beside one that is. The panel shall show per tool "5 hours" and "Week" with a bar, the percentage and the reset
  time, "Updated at" for an old value, and "No data yet" without any. From its reset time on a window shall never be shown
  as current usage. Settings → General shall have "Show account usage beside the menu bar icon"
  (`AppSettings.menuBarShowsUsage`, on by default), which hides the number only. VoiceOver reads the tool, the window, the
  percentage, "near the limit" and the times. Light and dark; EN and VI.
- **Rationale:** PO, 2026-12-07: see the account's usage without opening a tool.
- **Acceptance:** (1) the item's text in each state, EN and VI; (2) the reset moment; (3) the switch, remembered; (4) renders
  of the item and the panel; (5) a real-pointer click opens the panel (hosted).
- **Source:** ADR 2026-12-07 account-usage-display-rules; `App/Models/MenuBar/MenuBarUsage*.swift`,
  `App/ViewModels/Sessions/AccountUsageViewModel.swift`, `App/Services/MenuBar/MenuBarStatusItemImage.swift`,
  `App/Views/MenuBar/MenuBarUsageSection.swift`.
- **Verification hint:** `AppTests/MenuBarUsageTests.swift`, `AppTests/AccountUsageViewModelTests.swift`,
  `AppTests/MenuBarStatusItemImageTests.swift`, `AppTests/Snapshots/MenuBarUsageSnapshotTests.swift`,
  `scripts/live-check/audit3/steps/usage/`.

### FR-TERM-106 · Claude Code sessions Kite starts record usage, the user's status line unchanged
- **Statement:** Claude Code lines Kite types (New AI Session, the coordinator, Resume) shall carry `--settings <file>` whose
  status line records the 5-hour and weekly percentages and reset times, and then becomes the user's own effective status
  line (project local, shared project, user) with the same input, output, exit status, environment, folder and process
  id. With none configured it prints nothing. Whenever anything is in doubt (ADR), the plain line shall be typed. Kite
  shall store only percentages, reset times and the time seen, and write nothing under `~/.claude` or `~/.codex`. Codex
  usage shall come from its rollouts (FR-TERM-89), the newest report first.
- **Rationale:** the only documented local source of these numbers, without network or credentials.
- **Acceptance:** (1) the same bytes with and without the recorder for slow, failing, multi-line, coloured, missing and
  quoted commands; (2) the precedence, and a change while a session runs; (3) many sessions writing at once; (4) every case
  that keeps the plain line; (5) the decoders declare nothing else; (6) one check with the real Claude Code CLI.
- **Source:** ADR 2026-12-07 claude-status-line-recorder; `Packages/ProcessKit/Sources/ClaudeStatusLine/`,
  `Packages/ProcessKit/Sources/ProcessKit/AccountUsage/`, `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel+ClaudeLaunch.swift`.
- **Verification hint:** `Packages/ProcessKit/Tests/ProcessKitTests/AccountUsage/`,
  `Packages/ProcessKit/Tests/ProcessKitTests/AgentSessions/CodexUsageTests.swift`, `AppTests/TerminalClaudeLaunchTests.swift`.

### FR-TERM-107 · A folder path printed in the terminal opens in Finder
- **Statement:** A plain click (left button, no modifier, released on the pressed cell, no drag, click count 1) on a
  printed absolute or `~/` path that names an existing folder shall show that folder in a Finder window, inside or outside
  the project, while Settings → Shell → "Open folder paths with a single click" is on (default;
  `terminal.opensFolderPathsOnClick`); ⌘-click always does, and with the setting off only ⌘-click does. A package (an
  app, an `.xcodeproj`, any folder macOS shows as one file) is only selected in its parent folder; nothing is ever
  launched, and Finder is asked through `selectFile(nil, inFileViewerRootedAtPath:)`, never `open`. Symlinks are resolved
  first; nothing in or linked into an automounted folder is looked up, by a hover or a click. The path may be in
  quotes, backticks or parentheses, after a tool verb (`List(`), followed by `.`, `,`, `;`, `:`, `!`, `?` or a closer it
  does not open, soft-wrapped, or hold spaces (quoted, or unquoted when the longer reading, at most four more words,
  names a folder). Relative paths (`src/app`, `and/or`), `/`, `//x`, `~` and `~/` alone are not folder paths. Hovering
  such a path underlines it with the pointing hand (no tooltip without ⌘) once a check off the main actor found the
  folder; a plain click needs that check, a ⌘-click made before it finished goes on as without the link (selects or
  is sent to the program) and opens the folder on the release. OSC 8 links and URLs win; an image path that names an image wins. The folder
  opens after the double-click time (`NSEvent.doubleClickInterval`), and a second press cancels it, so a double click
  selects the word and opens nothing. While the program reports the mouse, a found folder's click is not sent to it; a
  drag from it is sent whole (press, motion, release), and a double click on it is sent whole and opens nothing.
- **Rationale:** PO 2026-12-09: a printed folder such as `/Users/…/file-mau` should open Finder on a click. ADR
  2026-12-09 "folder paths open in Finder on a plain click".
- **Acceptance:** (1) the readings of each form above and none for relative paths, URLs and `//`; (2) a folder opens,
  a package or a link to one is selected, a file, a missing name, a link loop or a name under an automount gives nothing;
  (3) on the view with a spy: plain click and ⌘-click open (⌘-click also before the hover's check), a package is revealed, other text, a drag, a double click and
  the setting off open nothing, the hover underlines only after the check; with mouse reporting nothing of the click is
  written, a drag and a double click are written as without the feature; (4) the handler asks Finder's file viewer,
  never `open`, and selects the folder when that fails; (5) the setting's key, default, strings EN and VI;
  (6) hosted rows with the real pointer: Split, Tabs, full screen, dark, Vietnamese, the setting off, after a relaunch,
  a program that reports the mouse, a package that is not launched.
- **Source:** brief FOLDERLINK; `TerminalImagePathDetector+Folders`, `TerminalFolderPathResolver`,
  `TerminalGridView+ImageClick`, `TerminalGridView+FolderClick`, `WorkspaceTerminalLinkHandler.openFolder`.
- **Verification hint:** `TerminalCoreTests/Links/FolderPathDetectorTests.swift` (1);
  `TerminalKitTests/Links/FolderPathResolverTests.swift` (2); `TerminalKitTests/Links/FolderPathClickTests.swift` (3);
  `WorkspaceTerminalLinkHandlerTests.swift::folderIsShownInFinderAndNeverOpened` (4);
  `AppTests/TerminalBehaviorSettingsTests.swift`, `SettingsLocalizationTests.swift` (5);
  `scripts/live-check/audit3/steps/folderlink/` (6).

## ENV — Shell environment

### FR-TERM-108 · A resumed Claude Code session keeps Remote Control and its added folders
- A Claude Code tab remembers, with its session id (FR-TERM-94), what the session was started with that a resume must
  type again: `--remote-control` on or off, the name given to it, and every `--add-dir` folder. Kite reads them from the
  running `claude` process's own arguments (`KERN_PROCARGS2`, current user only, once per process), so a session the
  user started by hand counts as much as one Kite typed; nothing else of the arguments is kept or logged.
- Remote Control turned on inside a running session (`/remote-control`) never shows in the arguments: Kite also reads
  that one process's Claude Code pid file (`sessions/<pid>.json` in its config folder, on every probe round). A
  non-empty `bridgeSessionId` turns Remote Control on; the arguments' name wins, else the file's `name`. A missing,
  unreadable or unknown-shaped file falls back to the arguments, shows no error and logs one line by name only.
- Resume, Resume All and the update resume type `claude --resume <id> --remote-control [name] --add-dir <folder> …`,
  every value through `ShellWord`. A folder that is no longer a folder is left out (the log counts it, never names it);
  a name that cannot be typed safely or reads as an option is left out while Remote Control stays on.
- Codex lines and the session picker (no or an invalid id) are unchanged. An older record without these fields resumes
  as before. ADR 2026-12-16 resume-keeps-remote-control-from-the-process-arguments.

### FR-ENV-01 · Resolve the login shell
- **Statement:** Kite shall take the user's login shell from `$SHELL` if it is an absolute path to an executable
  non-directory file. Otherwise it uses the account's shell from the user database (`getpwuid_r(getuid())`), with
  the same check. Otherwise there is no shell (`nil`). No shell path is hardcoded.
- **Rationale:** `CLAUDE.md §4`: "read the user's login shell (from `$SHELL`, fallback to the account's shell via
  `getpwuid`)".
- **Acceptance:** (1) `$SHELL` wins when usable. (2) A missing, relative, non-executable or directory `$SHELL`
  falls back to the account shell. (3) If both are invalid, the result is `nil`.
- **Source:** `CLAUDE.md §4`; PROMPT "Scope — IN" 3; DECISIONS 2026-10-29 "Step 2" (relative `$SHELL` rejected).
- **Verification hint:** `LoginShellResolverTests.swift::usesShellVariableWhenExecutable`,
  `::fallsBackToAccountShellWhenShellVariableMissing`, `::fallsBackToAccountShellWhenShellVariableNotExecutable`,
  `::fallsBackWhenShellVariableIsMissingFileOrRelative`, `::bothInvalidReturnsNil`, `::directoryIsRejected`,
  `::accountShellPathReadsUserDatabase`.

### FR-ENV-02 · Capture the environment once at startup
- **Statement:** At app start, Kite shall run `<shell> -l -i -c "printf '%s' '<marker>'; env -0"` once, with stdin
  as the null device. It parses only the NUL-separated entries after the first marker and injects the result into
  git and every terminal session. Later requests reuse the same result.
- **Rationale:** `CLAUDE.md §4` ("capture the login-shell environment once at startup … so PATH includes
  nvm/brew/etc."); DECISIONS 2026-10-29 "Step 2" (resolved once by the composition root).
- **Acceptance:** (1) Concurrent and repeated `load()` calls ask the provider exactly once. (2) Output printed
  before the marker by rc files is ignored. (3) Values may contain `=` or newlines; Unicode is kept; invalid
  entries are skipped; the last duplicate wins.
- **Source:** `CLAUDE.md §4`; PROMPT "Scope — IN" 3; DECISIONS 2026-10-29 "Step 2 ProcessKit accepted".
- **Verification hint:** `ShellEnvironmentLoaderTests.swift::concurrentAndRepeatedLoadsResolveExactlyOnce`,
  `::loadBecomesReadyWithTheProvidersEnvironment`; `LoginShellEnvironmentProviderTests.swift::successReturnsParsedLoginEnvironment`;
  `EnvironmentOutputParserTests.swift::ignoresNoiseBeforeMarker`, `::usesFirstMarkerOccurrence`, `::valueMayContainEquals`,
  `::valueMayContainNewline`, `::unicodeNameAndValue`, `::duplicateNameLastWins`, `::invalidUTF8EntryIsSkipped`.

### FR-ENV-03 · Timeout and fallback with a logged warning
- **Statement:** Kite shall stop the capture after `ProcessKitTiming.loginShellEnvironmentTimeout` (10 s). On any
  failure (no usable shell, launch failure, timeout, cancellation, non-zero exit, missing marker, no valid entries)
  it uses the app's own environment, records the reason in `ShellEnvironmentSource.fallback(reason)`, and logs a
  warning that contains only the shell path and the reason.
- **Rationale:** PROMPT: "with timeout and a clear fallback + logged warning if it fails".
- **Acceptance:** Each failure kind gives `.fallback` with its own reason. With no usable shell, nothing is run.
- **Source:** PROMPT "Scope — IN" 3; `CLAUDE.md §4`; DECISIONS 2026-10-29 "Step 2 ProcessKit accepted".
- **Verification hint:** `LoginShellEnvironmentProviderTests.swift::timeoutFallsBack`, `::unsuccessfulExitFallsBack`,
  `::missingMarkerFallsBack`, `::markerWithoutEntriesFallsBackAsUnparsable`, `::noUsableShellFallsBackWithoutRunning`;
  `ShellEnvironmentTests.swift::fallbackReasonsAreDistinguished`. Warning text: code review
  (`LoginShellEnvironmentProvider.fallback`); no test asserts the log line. No provider test covers the
  launch-failure or cancellation fallbacks.

### FR-ENV-04 · Fallback notice
- **Statement:** When the environment comes from the fallback, Kite shall show a dismissible notice in the terminal
  panel ("Your login shell environment could not be loaded, … Some tools may be missing from PATH.").
- **Rationale:** PROMPT: "a clear fallback".
- **Acceptance:** (1) The notice is shown for `.fallback` and never for `.loginShell`. (2) Dismiss hides it.
- **Source:** PROMPT "Scope — IN" 3.
- **Verification hint:** `TerminalTabsLifecycleTests.swift::fallbackSourceShowsDismissibleNotice`, `::loginShellSourceShowsNoNotice`.

### FR-ENV-05 · Startup does not wait for the shell
- **Statement:** Kite shall resolve the environment in the background. The window, the welcome screen and the file
  tree do not wait for it; only git and the terminal wait, and they show loading states.
- **Rationale:** `CLAUDE.md §7` (fast launch); rc files can be slow.
- **Acceptance:** (1) The loader starts in `.loading`. (2) The tree loads while git still waits. (3) Constructing
  `AppEnvironment` never spawns the shell; `start()` does.
- **Source:** `CLAUDE.md §7`; `App/Composition/AppEnvironment.swift` `start()`.
- **Verification hint:** `ShellEnvironmentLoaderTests.swift::startsLoading`;
  `WorkspaceViewModelTests.swift::gitShowsLoadingWhileTheEnvironmentLoadsAndTheTreeDoesNotWait`.

### FR-ENV-06 · Locate executables on the resolved PATH
- **Statement:** Kite shall find executables (for example `git`) by name on the resolved environment's `PATH`,
  using the first executable, non-directory match. It never uses a hardcoded location.
- **Rationale:** `CLAUDE.md §4`: "Resolve executables (git, user shell) at runtime".
- **Acceptance:** (1) The first PATH entry wins. (2) Missing, non-executable or directory matches give `nil`. (3) A
  name containing `/` and an empty name give `nil`. (4) No `PATH` gives `nil`.
- **Source:** `CLAUDE.md §4`.
- **Verification hint:** `PathExecutableLocatorTests.swift::findsExecutableOnPath`, `::nilWhenAbsent`,
  `::nilForNonExecutableFile`, `::nilForDirectory`, `::firstPathEntryWins`, `::nilForNameWithSlashOrEmptyName`, `::nilWithoutPath`.

---

## SET — Settings

### FR-SET-01 · One typed settings model
- **Statement:** Kite shall define every setting as a typed `SettingsKey<Value>` (stable name + default value) in
  the single enum `AppSettings`, and persist values through the injected `SettingsStore`. The store JSON-encodes
  each value as `Data` in `UserDefaults` under the key's name. A missing or undecodable value yields the default.
  Only key names are logged, never values.
- **Rationale:** `CLAUDE.md §4`: "one typed `Settings` model with typed keys …, persisted via `UserDefaults`,
  default values defined in one place". The enum is named `AppSettings` so it does not shadow SwiftUI's `Settings`.
- **Acceptance:** (1) Defaults are returned when nothing is stored. (2) Every value type used round-trips. (3)
  Corrupt data, or a value that is not `Data`, yields the default. (4) The data is stored under the key name.
- **Source:** `CLAUDE.md §4`; `App/Settings/AppSettings.swift`, `App/Settings/UserDefaultsSettingsStore.swift`.
- **Verification hint:** `UserDefaultsSettingsStoreTests.swift::returnsDefaultsWhenNothingIsStored`, `::storesJSONDataUnderKeyName`,
  `::corruptDataYieldsDefault`, `::nonDataValueYieldsDefault`; `SettingsKeyTests.swift::keepsNameAndDefaultValue`.

### Settings keys (FR-SET-02 to FR-SET-09, FR-SET-11 to FR-SET-14, FR-SET-19 to FR-SET-23, FR-SET-25 to FR-SET-27)
Rationale for all: one typed key per persisted value (`CLAUDE.md §4`). Source for all: `App/Settings/AppSettings.swift`
(copied from code). Acceptance for each: the key exists with exactly this name, type and default, and is read and
written only through `AppSettings`.

| ID | Statement: Kite shall persist … | Key name | Type | Default | Verification hint |
|---|---|---|---|---|---|
| FR-SET-02 | the recent projects, most recent first | `projects.recent` | `[URL]` | `[]` | `UserDefaultsSettingsStoreTests.swift::roundTripsURLList`; `ProjectPickerViewModelTests.swift::openViaPickerReturnsTheProjectAndPersistsRecents`; `UserDefaultsSettingsStoreTests.swift::returnsDefaultsWhenNothingIsStored` |
| FR-SET-03 | (legacy) the last opened project of the single-window app: read once at launch to migrate it into `projects.open` (FR-SET-11), then cleared to `nil`; never written otherwise | `projects.lastOpened` | `URL?` | `nil` | `UserDefaultsSettingsStoreTests.swift::roundTripsOptionalURLIncludingBackToNil`; `ProjectRestoreTests.swift::migratesTheLegacyLastOpenedProjectOnce`, `::storedOpenProjectsWinOverTheLegacyValue`, `::missingLegacyProjectRestoresNothingWithoutError`; `UserDefaultsSettingsStoreTests.swift::returnsDefaultsWhenNothingIsStored` |
| FR-SET-04 | the sidebar width (pt) | `layout.sidebarWidth` | `Double` | `Layout.sidebarDefaultWidth` = 240 | `UserDefaultsSettingsStoreTests.swift::roundTripsDouble`; `WorkspaceLayoutViewModelTests.swift::defaultsWhenNothingStored`; `UserDefaultsSettingsStoreTests.swift::returnsDefaultsWhenNothingIsStored` |
| FR-SET-05 | the bottom panel height (pt) | `layout.bottomPanelHeight` | `Double` | `Layout.bottomPanelDefaultHeight` = 220 | `WorkspaceLayoutViewModelTests.swift::defaultsWhenNothingStored`, `::initialSizesReadFromStore`; `UserDefaultsSettingsStoreTests.swift::returnsDefaultsWhenNothingIsStored` |
| FR-SET-06 | whether the tree shows hidden files | `fileTree.showHiddenFiles` | `Bool` | `false` | `UserDefaultsSettingsStoreTests.swift::roundTripsBool`; `FileTreeViewModelTests.swift::hiddenToggleReloadsOnlyLoadedFoldersAndKeepsExpansion`; `UserDefaultsSettingsStoreTests.swift::returnsDefaultsWhenNothingIsStored` |
| FR-SET-07 | whether the tree respects `.gitignore` | `fileTree.respectGitignore` | `Bool` | `true` | `FileTreeViewModelTests.swift::ignoredPathsFromTheCheckerAreDropped`; `UserDefaultsSettingsStoreTests.swift::returnsDefaultsWhenNothingIsStored` |
| FR-SET-08 | the terminal font family (`nil` = system monospaced) | `terminal.fontName` | `String?` | `nil` | `UserDefaultsSettingsStoreTests.swift::roundTripsOptionalString`; `TerminalTabsViewModelTests.swift::nilFontNameUsesSystemMonospacedFont`; `UserDefaultsSettingsStoreTests.swift::returnsDefaultsWhenNothingIsStored` |
| FR-SET-09 | the terminal font size (pt) | `terminal.fontSize` | `Double` | `Layout.terminalDefaultFontSize` = 13 | `TerminalTabsViewModelTests.swift::configurationUsesProjectRootAndFontFromSettings`; `UserDefaultsSettingsStoreTests.swift::returnsDefaultsWhenNothingIsStored` |
| FR-SET-11 | the open project windows, canonical URLs in open order (FR-PRJ-06) | `projects.open` | `[URL]` | `[]` | `UserDefaultsSettingsStoreTests.swift::roundTripsURLList`; `WorkspaceRegistryTests.swift::sameURLTwiceReturnsTheSameWorkspaceWithOneEntry`, `::twoURLsGetIndependentWorkspaces`, `::closingAEndsOnlyItsTerminalsAndDropsItFromTheList`, `::terminationEndsEverySessionAndKeepsTheList`; `ProjectRestoreTests.swift::returnsExistingStoredProjectsInOrder`, `::dropsMissingProjectsSilentlyAndRewritesTheList`; `UserDefaultsSettingsStoreTests.swift::returnsDefaultsWhenNothingIsStored` |
| FR-SET-12 | the app theme | `appearance.theme` | `ThemeID` | `.kiteSky` | `ThemeSettingsTests.swift::keysAndDefaults`, `::roundTripsEveryAppTheme`, `::unknownStoredValuesDecodeToTheDefaults` |
| FR-SET-13 | the app-wide appearance (System / Light / Dark) | `appearance.mode` | `AppearancePreference` | `.system` | `ThemeSettingsTests.swift::keysAndDefaults`, `::roundTripsEveryAppearance`, `::unknownStoredValuesDecodeToTheDefaults` |
| FR-SET-14 | the terminal theme: "Match app theme" or a theme, stored as one string | `terminal.theme` | `TerminalThemeChoice` | `.matchAppTheme` | `ThemeSettingsTests.swift::roundTripsEveryTerminalThemeChoice`, `::storedEncodingIsAPlainString`, `::unknownStoredValuesDecodeToTheDefaults`, `::malformedStoredValuesDecodeToTheDefaults` |
| FR-SET-19 | the editor font size (pt); `nil` = not edited yet, the editor then uses the stored terminal size (migration: no visible change for an existing user); the first edit (Settings stepper, View > Bigger / Smaller / Actual Size) stores a value, clamped to `Limits.minCodeFontSize` … `maxCodeFontSize` | `editor.fontSize` | `Double?` | `nil` (Actual Size: `Layout.editorDefaultFontSize` = 12.5) | `AppearanceFontSizeSettingsTests.swift::defaults`, `::editorAndSidebarSizesRoundTrip`, `::editorSizeFollowsTheStoredTerminalSizeUntilFirstEdited`, `::storedOutOfRangeSizesAreClamped` |
| FR-SET-20 | the sidebar text size (Small / Medium / Large) | `appearance.sidebarTextSize` | `SidebarTextSize` | `.medium` | `AppearanceFontSizeSettingsTests.swift::defaults`, `::editorAndSidebarSizesRoundTrip` |
| FR-SET-21 | the terminal tabs open per project (custom names and folders in strip order, selected tab; versioned), most recently written project first (FR-TERM-18) | `terminal.openTabs` | `[TerminalTabsRecord]` | `[]` | `TerminalTabsRestoreTests.swift::recordRoundTripsThroughJSON`, `::everyChangeIsWritten`, `::projectsAreRememberedApartAndCapped` |
| FR-SET-22 | whether a project's terminal tabs are restored when it opens (Settings → General → Restore terminal tabs) | `terminal.restoresTabs` | `Bool` | `true` | `RestoreTerminalTabsSettingsTests.swift::theSwitchReadsAndWritesItsKey`; `TerminalTabsRestoreTests.swift::toggleOffOpensOneTabAndForgetsTheProject` |
| FR-SET-23 | whether the updater checks the release feed on its own schedule (Settings → General → Check for updates automatically; FR-SET-24) | `updates.checksAutomatically` | `Bool` | `true` | `UpdatesViewModelTests.swift::theSettingIsOnByDefaultUnderItsKey`, `::theSwitchPersistsAndReachesTheUpdater` |
| FR-SET-25 | whether new terminal tabs start zsh with shell integration (Settings → General → Shell integration (zsh), FR-TERM-19); read at each new tab | `terminal.shellIntegration` | `Bool` | `true` | `ShellIntegrationSettingsTests.swift::theSwitchIsOnByDefaultAndWritesItsKey`, `::newTabsGetTheSetupOnlyWhileTheSettingIsOn` |
| FR-SET-26 | whether the commands run in each project's terminals are remembered (Settings → General → Remember terminal commands, FR-TERM-20); read at each command; off stops recording and keeps what is saved | `terminal.commandHistory` | `Bool` | `true` | `CommandHistoryRecordingTests.swift::theSettingIsOnByDefault`, `::turningRecordingOffRecordsNothingAndKeepsWhatIsSaved`, `::theGeneralSwitchWritesTheSetting` |
| FR-SET-27 | whether a restored terminal tab also shows the output it had (Settings → General → Restore terminal output, under Restore terminal tabs, FR-TERM-25); read at each project close and quit; off stops saving and deletes nothing | `terminal.restoresScrollback` | `Bool` | `true` | `RestoreTerminalOutputSettingsTests.swift::theSwitchReadsAndWritesItsKey`; `TerminalScrollbackRestoreTests.swift::outputOffSavesNothingAndDeletesNothing` |
| FR-SET-28 | whether Shift-Return in a terminal sends ESC CR, a new line in Claude Code's prompt (Settings → Shell → Behavior; FR-TERM-28) | `terminal.shiftReturnSendsNewline` | `Bool` | `true` | `TerminalBehaviorSettingsTests.swift::keysAndDefaults`, `::eachControlWritesOnlyItsKey`, `::roundTripsThroughUserDefaults` |
| FR-SET-29 | where ⌘T and "+" start a new terminal tab: the project folder or the current tab's folder (FR-TERM-29) | `terminal.newTabFolder` | `TerminalNewTabFolder` | `.projectFolder` | `TerminalBehaviorSettingsTests.swift::keysAndDefaults`, `::roundTripsThroughUserDefaults`, `::unknownStoredFolderReadsAsTheProjectFolder` |
| FR-SET-30 | whether finishing a mouse selection in a terminal copies it (FR-TERM-30) | `terminal.copiesOnSelect` | `Bool` | `false` | `TerminalBehaviorSettingsTests.swift::keysAndDefaults`, `::eachControlWritesOnlyItsKey`, `::roundTripsThroughUserDefaults` |

Phase 1 had no settings UI. Step 13 added the Settings window (FR-SET-15 to FR-SET-18) for the theme, appearance,
terminal theme and font keys, and for the file tree defaults (FR-SET-06/07, which each window's tree options menu
also sets). The pane sizes are still set by dragging only.

### FR-SET-10 · Test isolation of settings
- **Statement:** When launched with `KITE_UNDER_TEST=1` (set by the `Kite` scheme's test action), Kite shall use an
  in-memory settings store that never touches the user's defaults, and shall not restore the last project.
- **Rationale:** `CLAUDE.md §8`: no test depends on the developer's machine state (`docs/slp/reports/07a-app-shell.md`
  "Issues found outside scope").
- **Acceptance:** (1) The scheme sets the variable. (2) The isolated store does not see the real defaults. (3)
  Nothing is restored.
- **Source:** `CLAUDE.md §8`; `App/Constants/LaunchEnvironment.swift`, `App/Settings/InMemorySettingsStore.swift`.
- **Verification hint:** `AppEnvironmentIsolationTests.swift::schemeSetsUnderTestVariable`,
  `::isolatedStoreDoesNotSeeRealDefaults`, `::underTestRestoresNothing`.

### FR-SET-15 · Settings window
- **Statement:** Kite shall have a Settings window, opened from the app menu's Settings item (⌘,, both provided by the
  SwiftUI `Settings` scene; no `ShortcutRegistry` entry), with three toolbar tabs: General, Appearance and Terminal.
  It is drawn in the app theme (palette and accent) like every other window. Every control applies its change at
  once (no OK / Apply button) and the window shares the one settings model of the composition root.
- **Rationale:** Supervisor charter step 13; `CLAUDE.md §4` (typed settings, one model).
- **Acceptance:** (1) The scene exists and is given the shared models. (2) The three tabs render in light and dark.
  (3) The window follows the theme. (4) ⌘, opens it (manual).
- **Source:** `App/KiteApp.swift`, `App/Views/Settings/SettingsView.swift`.
- **Verification hint:** renders `SettingsSnapshotTests.swift::appearanceTab`, `::terminalTab` (opt-in); code review
  of `KiteApp.swift`. Manual: ⌘, in the running app.

### FR-SET-16 · General tab: file tree defaults
- **Statement:** The General tab shall show "Show hidden files" and "Respect .gitignore", labelled as defaults for
  windows opened from now on. They write `fileTree.showHiddenFiles` / `fileTree.respectGitignore`; each window keeps
  its own toggles in its tree's View Options (which also write the defaults), and the tab re-reads the store when it
  appears.
- **Rationale:** Brief 13 Round C ("keeps General non-empty without inventing features").
- **Acceptance:** (1) Each toggle writes its key. (2) A change from a window shows after a refresh. (3) A new window's
  tree starts from the defaults.
- **Source:** `App/ViewModels/Settings/GeneralSettingsViewModel.swift`, `App/Views/Settings/GeneralSettingsView.swift`.
- **Verification hint:** `GeneralSettingsViewModelTests.swift::eachToggleWritesItsKey`, `::refreshShowsAChangeMadeByAWindow`,
  `::aNewWindowTreeStartsFromTheDefaults`, `::startsFromTheStoredDefaults`.

### FR-SET-17 · Appearance tab: appearance and theme cards
- **Statement:** The Appearance tab shall have a System / Light / Dark segmented picker (`appearance.mode`) and the six
  themes as a 3 × 2 grid of preview cards (`appearance.theme`). A card is a miniature window drawn from that theme's
  tokens in the current appearance (tinted sidebar with tree rows and a selection bar, content area, terminal strip
  with ANSI bars, accent dot) with the localized theme name under it. The selected card has an accent ring, a check
  mark and the selected accessibility trait; VoiceOver reads "<name>, theme". Cards are focusable: Tab moves between
  them, the arrow keys move within the grid (no wrap), Space / Return or a click picks one.
- **Rationale:** Brief 13 Round C item 2.
- **Acceptance:** (1) Arrow movement is correct at every edge. (2) The card labels are localized EN + VI. (3) The card
  ring and check mark pass the contrast guard. (4) The cards render in light, dark and Vietnamese without clipping.
  (5) Keyboard and VoiceOver work in the running app (manual).
- **Step 22:** the tab also has the "Editor font size" stepper (FR-VIEW-01, `editor.fontSize`) and the "Sidebar text
  size" picker (FR-VIEW-03, `appearance.sidebarTextSize`).
- **Source:** `App/Views/Settings/AppearanceSettingsView.swift`, `ThemeGridView.swift`, `ThemePreviewCard.swift`,
  `ThemeThumbnailView.swift`, `App/Models/Settings/ThemeGridNavigation.swift`.
- **Verification hint:** `ThemeGridNavigationTests.swift::horizontalMovesStayInTheRow`,
  `::verticalMovesChangeTheRowAndStopAtTheEdges`; `SettingsLocalizationTests.swift::appearanceOptionsAndCardLabelReadTheTable`;
  `UIContrastGuardTests.swift::everyUIPairMeetsItsThreshold` (pairs in `SettingsContrastPairs.swift`); renders
  `SettingsSnapshotTests.swift::appearanceTab`, `::appearanceTabInVietnamese`.

### FR-SET-18 · Terminal tab: theme, font, size, preview
- **Statement:** The Terminal tab shall have a theme picker ("Match app theme", then the six themes;
  `terminal.theme`), a font picker ("System monospaced" = `nil`, then the installed monospaced families from an
  injected `MonospacedFontListing`; a stored font that is not listed stays selectable; `terminal.fontName`), a size
  stepper in steps of `Limits.fontSizeStepperStep` within the size limits with the value shown in the user's locale
  (`terminal.fontSize`), and a live preview of sample shell output drawn in the chosen font and the effective terminal
  theme's colours (no shell runs).
- **Rationale:** Brief 13 Round C item 2.
- **Acceptance:** (1) Font options come from the lister, system first. (2) Each control writes the shared model and
  the store. (3) The size is clamped. (4) "Match app theme" follows the app theme; a chosen theme wins. (5) Every
  preview colour reads at 7:1 on the terminal background in every theme. (6) The tab renders in light and dark.
- **Source:** `App/ViewModels/Settings/TerminalSettingsViewModel.swift`, `App/Views/Settings/TerminalSettingsView.swift`,
  `TerminalPreviewView.swift`, `App/Models/Settings/TerminalPreviewSample.swift`, `App/Services/Settings/FontManagerMonospacedFontLister.swift`.
- **Verification hint:** `TerminalSettingsViewModelTests.swift::fontOptionsAreTheSystemFontThenTheListersFamilies`,
  `::aStoredFontThatIsNotListedStaysSelectable`, `::choosingAFontWritesTheModelAndTheStore`,
  `::fontSizeIsClampedToTheSettingsLimits`, `::fontSizeTextUsesTheLocaleAndAtMostOneDecimal`,
  `::matchAppThemeFollowsTheAppThemeAndASpecificThemeWins`;
  `TerminalPreviewSampleTests.swift::everyPreviewColourReadsOnTheTerminalBackground`; render
  `SettingsSnapshotTests.swift::terminalTab`. The real `FontManagerMonospacedFontLister` has no test (machine fonts).

### FR-SET-24 · Updates: Check for Updates… and the automatic check
- **Statement:** Kite shall check for new versions with Sparkle (DECISIONS N1). The app menu shall have "Check for
  Updates…" (VI "Kiểm tra cập nhật…") right after About Kite, with no shortcut in either keymap preset; it starts a
  check whose progress and result are Sparkle's own windows, and it is disabled while a check runs and in a build
  without an updater. Settings → General shall end with an Updates group holding the "Check for updates
  automatically" switch (`updates.checksAutomatically`, FR-SET-23, on by default), applied to Sparkle at launch and on
  every change; its hint says the check reads only the release feed, or that updates are off in this build. The
  real updater starts only outside tests and only when the build has both a feed URL and a public key (`SUFeedURL`,
  `SUPublicEDKey` from the build settings `KITE_SPARKLE_FEED_URL`, Release only, and `KITE_SPARKLE_PUBLIC_KEY`);
  Sparkle never shows its own first-launch permission prompt.
- **Rationale:** User decision 2026-11-11 (brief N1): 1.0.0 ships with updates from the public releases repo.
- **Acceptance:** (1) No updater under tests or without a feed or key; the item is then disabled. (2) The item is
  right after About Kite, without a key equivalent. (3) The switch defaults on, persists and reaches the updater;
  an equal value is not written again. (4) A check reaches the updater only while it can check. (5) EN and VI, light
  and dark, Medium and Extra Large render without clipping. (6) A real check against the feed (manual, Release with
  the key).
- **Source:** `App/Composition/AppEnvironment+Updates.swift`, `App/Services/Updates/SparkleUpdateChecker.swift`,
  `App/ViewModels/Updates/UpdatesViewModel.swift`, `App/Models/Updates/UpdateFeedConfiguration.swift`,
  `App/Commands/UpdateCommands.swift`, `App/Views/Settings/UpdatesSettingsSection.swift`,
  `Packages/CoreKit/Sources/CoreKit/UpdateChecking.swift`; `project.yml`.
- **Verification hint:** `UpdatesWiringTests.swift::theRealUpdaterIsMadeOnlyOutsideTestsWithACompleteConfiguration`,
  `::theDebugBuildHasNoFeedNoKeyAndNoUpdater`, `::checkForUpdatesFollowsAboutKiteAndIsDisabledWithoutAnUpdater`,
  `::aMissingOrUnusableValueIsIncomplete`; `UpdatesViewModelTests.swift`; renders `n1-updates-settings-*`
  (`UpdatesSettingsSnapshotTests.swift`). Manual: Check for Updates… in a Release build with the key.

### FR-SET-31 · Terminal cursor settings
- **Statement:** Settings → Terminal shall have a Cursor group under the font group: "Cursor shape" (Block, Bar,
  Underline; `terminal.cursorShape`, default Block) with the hint that a program can pick its own until it resets,
  and "Blink cursor" (`terminal.cursorBlinks`, default on) with the hint that it is steady with Reduce Motion or
  without focus. Both keys are typed `SettingsKey`s with their defaults in `AppSettings` (built from
  `TerminalCursorSetting.default`), stored on every change and applied live (FR-TERM-31). The terminal preview ends
  at a prompt with the chosen shape.
- **Rationale:** Step 50 W3 (L2).
- **Acceptance:** (1) Defaults Block and on. (2) Changes are stored and read back. (3) The pane edits the shared
  model. (4) EN and VI, light and dark, Small and Extra Large render without clipping.
- **Source:** `App/Settings/AppSettings.swift`, `AppearanceSettingsViewModel.swift`, `TerminalSettingsViewModel.swift`,
  `App/Views/Settings/TerminalCursorSettingsSection.swift`, `TerminalPreviewView.swift`, `TerminalPreviewCursor.swift`.
- **Verification hint:** `AppTests/TerminalCursorSettingsTests.swift` (1–3); renders `cursor-settings-terminal-*`
  (`TerminalCursorSnapshotTests.swift`, 4).

### FR-SET-32 · Settings → Terminal split into Terminal and Shell
- **Statement:** The Settings window shall have a Shell tab right after Terminal (EN "Shell", VI "Dòng lệnh"; SF Symbol
  `greaterthan.square`, not Terminal's `terminal`). Terminal keeps the looks: Theme and font, Cursor (FR-SET-31),
  Preview. Shell holds, in this order, the Behavior group (Shift-Return new line, New tabs open in, Copy on select;
  FR-SET-28 to FR-SET-30) and the Kite terminal group last (engine switch, Option as Meta, scrollback, scroll to bottom
  on input). Settings keys, defaults and stored values are unchanged. Search Everywhere's settings catalog lists
  Cursor shape and Blink cursor (opening Terminal) and the three Behavior rows (opening Shell), each focusing its
  control. Each of Terminal and Shell shows its last row whole at Extra Large without scrolling, in EN and VI. (Step 50
  X3c: the ⌘V image switch, FR-SET-35, and the background notification rows, FR-SET-33, are in Settings → General's AI
  agents group; in Shell's Behavior group they pushed its last row to 763 pt in a 718 pt pane at Extra Large.)
- **Rationale:** DECISIONS 2026-11-14 "Step 50: Settings → Terminal split" (the Cursor group pushed Terminal's last
  row to 914 pt in a 718 pt pane at Extra Large; the user's 2026-11-09 criterion is kept, not relaxed).
- **Acceptance:** (1) Tab order General, Editor, Appearance, Terminal, Shell, Keymap; one glyph per tab. (2) Shell's
  title in EN and VI. (3) The catalog maps cursor rows to Terminal, Behavior rows to Shell; choosing one opens that
  tab and its control takes the keyboard (Space flips a switch, arrows move a segmented control). (4) Last row whole
  at Extra Large on Terminal and on Shell, EN and VI. (5) The row of six tab chips fits the window at every text size.
  (6) Renders: both panes at Small and Extra Large, EN and VI, light and dark; the tab bar on every tab.
- **Source:** `App/Models/Settings/SettingsTab.swift`, `SettingsTab+Title.swift`, `SettingsControl.swift`,
  `App/Constants/SymbolName.swift`, `App/Views/Settings/ShellSettingsView.swift`, `TerminalSettingsView.swift`,
  `SettingsView.swift`, `TerminalCursorSettingsSection.swift`, `TerminalBehaviorSettingsSection.swift`;
  `App/Resources/Settings.xcstrings`, `Search.xcstrings`.
- **Verification hint:** `AppTests/SettingsShellTabTests.swift` (1–3), `EditorSettingsViewModelTests.swift::
  theEditorTabFollowsGeneralAndHoldsTheEditorControls` (1), `SettingsTabBarTests.swift::
  selectedTabIsARaisedChipWithALabel` (1), `SettingsAppearanceFitTests.swift::lastTerminalRowIsWholeAtExtraLarge`,
  `::lastShellRowIsWholeAtExtraLarge` (4), `SettingsTabChipWidthTests.swift::rowFitsTheWindow`,
  `::labelsFitTheSmallChip` (5); renders `cursor-settings-terminal-*`, `s50-settings-shell-*`, `fgD-settings-*` (6).


### FR-SET-35 · ⌘V pastes images into AI agents
- **Statement:** Settings → General shall have an "AI agents" group (VI "Agent AI", right after the AI Session
  group; step 50 X3c, moved from Settings → Shell → Behavior) whose first row is a switch "⌘V pastes images into AI
  agents" (VI "⌘V dán ảnh vào agent AI") with a hint line, stored as `terminal.pastesImagesIntoAgents` (default on;
  key and stored value unchanged by the move), read at each ⌘V (open tabs follow at once;
  FR-TERM-46). Search Everywhere finds it and opens General with it focused.
- **Acceptance:** key and default; the view model writes only its key; round trip through `UserDefaults`; the input
  behaviour follows the switch at once; the catalog puts it on General and choosing it from another tab opens General
  with the switch focused (Space flips it); the Shell pane's last row is whole at Extra Large and the General pane
  scrolls to its last row at Extra Large (EN, VI); renders at Small and Extra Large, EN and VI, light and dark.
- **Source:** `AppSettings.terminalPastesImagesIntoAgents`, `TerminalBehaviorSettingsViewModel`,
  `AIAgentsSettingsSection`, `GeneralSettingsView`, `SettingsControl.terminalPastesImagesIntoAgents`,
  `Settings.xcstrings`, `Search.xcstrings`. (FR-SET-33 and FR-SET-34 are left to the parallel Peer x3a.)
- **Verification hint:** `AppTests/TerminalBehaviorSettingsTests.swift`, `SettingsShellTabTests.swift::
  catalogPutsTheLooksOnTerminalAndTheBehaviourOnShell`, `::navigationOpensGeneralAndSpaceFlipsPasteImages`,
  `EditorSettingsViewModelTests.swift::theEditorTabFollowsGeneralAndHoldsTheEditorControls`,
  `SettingsAppearanceFitTests.swift::lastShellRowIsWholeAtExtraLarge`, `::generalPaneScrollsToItsLastRowAtExtraLarge`;
  renders `s50-notify-*` (General), `s50-settings-shell-*`.

### FR-SET-33 · Background notification settings
- **Statement:** Settings → General's AI agents group (FR-SET-35; step 50 X3c, moved from the end of Settings →
  Shell's Behavior group, which they pushed 45 pt past the window at Extra Large) shall end with two rows: the switch
  "Notify when a background tab needs attention" (off by default, `terminal.notifiesInBackground`) and the stepper
  "Notify after commands longer than" (default 30 s, 10–600 s in steps of 10, `terminal.longCommandSeconds`; disabled
  while the switch is off; hint: needs shell integration). Turning the switch on asks macOS for permission once (only
  while never asked; never at launch). When macOS does not allow notifications, the switch stays on but inert, its
  hint says so and an "Open System Settings" button opens System Settings → Notifications. A failure to ask is shown
  in the hint. EN and VI; the General pane scrolls to its last row at Extra Large and Shell's last row is whole.
- **Rationale:** Supervisor decision 2026-11-14 item 2 (off by default, permission on first switch-on).
- **Acceptance:** (1) Defaults, no question at launch. (2) Granted, denied, not determined, failure. (3) The denied
  hint and button. (4) Threshold stored and clamped. (5) At Extra Large, EN and VI: Shell's last row whole, General
  scrolls to its last row.
  (6) Renders: off, on, denied at Small and Extra Large, EN and VI, light and dark.
- **Source:** `App/Settings/AppSettings.swift`, `App/ViewModels/Settings/TerminalNotificationSettingsViewModel.swift`,
  `App/Views/Settings/TerminalNotificationSettingsRows.swift`, `AIAgentsSettingsSection.swift`.
- **Verification hint:** `AppTests/TerminalNotificationSettingsTests.swift` (1–4),
  `SettingsAppearanceFitTests.swift::lastShellRowIsWholeAtExtraLarge`, `::generalPaneScrollsToItsLastRowAtExtraLarge`
  (5); renders `s50-notify-*` (the General pane; 6).

---

### FR-SET-40 · Default AI agent and the Custom command
- **Statement:** Settings → General → AI Session shall have a "Default agent" row (VI "Agent mặc định"), a segmented
  control Claude Code / Codex / Custom stored as `terminal.aiDefaultAgent` (default: none chosen, which reads as Custom
  while a custom command is set, so a command stored before step 50 keeps starting, else Claude Code), above the
  existing command field, now the Custom command (`terminal.aiSessionCommand`, VoiceOver "Custom command"; Custom is
  set while the value is not empty and not `claude`). Choosing a default forgets the last-used agent
  (`terminal.aiLastUsedAgent`), so the sparkle starts the new default at once; re-reading the pane writes nothing.
  The command field shows only while Custom is the default agent (follow-up f1: with Claude Code or Codex it showed
  "claude", which neither runs); the stored command is kept while it is hidden.
- **Rationale:** Step 50 A2, Supervisor decision 5.
- **Acceptance:** shown default when none chosen and with a stored command; a choice is stored and clears the
  last-used agent; refresh reads without writing; the field shows for Custom only (view model and hosted pane; one
  click on Custom shows it, on Claude Code hides it, within 100 ms) and keeps the stored command; EN and VI strings;
  renders at Small and Extra Large, EN and VI, light and dark.
- **Source:** brief `docs/slp/briefs/50-peer-x5a.md` item 1; `AppSettings.aiDefaultAgent`, `aiLastUsedAgent`,
  `GeneralSettingsViewModel`, `GeneralSettingsView`.
- **Verification hint:** `AppTests/GeneralSettingsDefaultAgentTests.swift`, `GeneralSettingsCustomCommandTests.swift`,
  `GeneralSettingsAISessionTests.swift`, `SettingsLocalizationTests.swift`; renders
  `agent-general{,-custom}-{small,extraLarge}-{en,vi}-{light,dark}`.

## VIEW — Text size

Source: `docs/DECISIONS.md` 2026-10-30 "Scope added by the user: adjustable font size"; brief
`docs/slp/briefs/22-font-size.md`; ADR `docs/decisions/0028-adjustable-font-size.md`.

### FR-VIEW-01 · Bigger, Smaller, Actual Size for the code font
- **Statement:** The View menu shall have Bigger (⌘+, and ⌘= without Shift), Smaller (⌘−) and Actual Size (⌘0).
  Since step 42 B the key project window's keyboard focus picks the sizes (`CodeFontZoomTarget`): with its terminal
  focused only the terminal size changes; with an editor focused only the editor size; otherwise (Files, Changes, a
  popup, the Settings or Welcome window, no window) both, as follows. Enablement follows the same target (e.g. Bigger
  with the terminal focused is disabled only when the terminal size is at the max), and Actual Size resets only the
  target's size(s). The untargeted size is stored with its unchanged value, so an editor size never edited does not
  follow a zoomed terminal size at the next launch. The ⌘= alias runs the Bigger item itself, so it follows the same
  target. With both targeted, Bigger and Smaller shall move the editor and the terminal font size together by `Limits.codeFontZoomStep` (1 pt), each
  clamped to `Limits.minCodeFontSize` (8) … `maxCodeFontSize` (36); when a whole step would take either size past its
  limit both move by the smaller amount that lands it on the limit, so a difference between the two sizes is always
  kept. Bigger shall be disabled while either size is at the max, Smaller while either is at the min, Actual Size while
  both are at their defaults (`Layout.editorDefaultFontSize`, `Layout.terminalDefaultFontSize`); Actual Size returns
  each to its own default. Settings shall keep separate Editor (Appearance tab) and Terminal (Terminal tab) size
  steppers; the font family is unchanged (the editor uses the terminal family). The keys shall not conflict with any
  other item (⌘0 included) and shall not be swallowed by the terminal.
- **Rationale:** User scope (charter 1 and 2): readable code without a font family change.
- **Acceptance:** (1) Step, clamp, partial step, kept difference, Actual Size and enablement are table-tested.
  (2) Exactly one menu item per key in the real main menu; ⌘= reaches the hidden alias through
  `NSApp.mainMenu.performKeyEquivalent`, ⌘+ (Shift-=) reaches Bigger. (3) The terminal view declines ⌘+, ⌘=, ⌘−, ⌘0
  in both keyboard modes. (4) The sizes persist (FR-SET-09, FR-SET-19). (5) Focus → target, per-target step, partial
  step, reset and enablement are table-tested; in the hosted app a real zoom key with the terminal view first
  responder changes only the terminal size and sends no bytes to it, and with an editor focused only the editor size.
- **Source:** `App/Models/Settings/CodeFontZoom.swift`, `CodeFontZoomTarget.swift`, `App/Commands/CodeFontZoomTarget+Workspace.swift`, `CodeFontSizes.swift`, `App/ViewModels/Settings/AppearanceSettingsViewModel+CodeFontZoom.swift`,
  `App/Commands/ViewCommands.swift`, `CodeFontBiggerAlias.swift`, `App/KiteAppDelegate.swift`, `App/Shortcuts/ShortcutRegistry.swift`.
- **Verification hint:** `CodeFontZoomTests.swift`; `CodeFontZoomTargetTests.swift`;
  `CodeFontZoomFocusTests.swift::terminalFocusedZoomsOnlyTheTerminalAndSendsNoBytes`, `::editorFocusedZoomsOnlyTheEditor`,
  `::noCodeFocusZoomsBoth`; `AppearanceFontSizeSettingsTests.swift::biggerSmallerAndActualSizeMoveBothSizesAndPersist`,
  `::menuEnablementAtTheLimitsAndTheDefaults`; `ViewMenuTests.swift` (`::aliasActionRunsBigger`);
  `TerminalZoomKeyEquivalentTests.swift`; renders `TerminalReadingSnapshotTests` (`read-zoomed-*`).

### FR-VIEW-02 · Size changes apply live to every editor and terminal
- **Statement:** A code font size change shall reach every open editor and terminal session of every window at once.
  In the terminal the grid shall reflow and the pty window size shall be updated (`TIOCSWINSZ`, so the shell gets
  SIGWINCH). In the editor the line height and gutter width shall follow the new font and the line at the top of the
  viewport shall stay at the top.
- **Rationale:** Charter 1.
- **Acceptance:** (1) Two terminal panels over one settings model both receive the new size. (2) Two editors'
  configurations both report it, and building a configuration observes the size. (3) `TIOCGWINSZ` after a font change
  equals the terminal's new cols/rows (fewer for a bigger font). (4) The top visible line is kept across a font change
  on a 5000-line document, and the gutter widens.
- **Source:** `App/ViewModels/Editor/EditorViewModel.swift` (`configuration` reads the shared model),
  `App/ViewModels/Terminal/TerminalAppearanceSync.swift`, `Packages/EditorKit/Sources/EditorKit/EditorController+TopLine.swift`,
  `Packages/TerminalKit/Sources/TerminalKit/Session/KiteTerminalSession+View.swift` (`apply(fontName:size:)`).
- **Verification hint:** `CodeFontLivePropagationTests.swift`; `EditorFontChangeTests.swift`. Renders: `FontSizeSnapshotTests.swift::editorAndTerminalAtTheMinimumSize`, `::…MaximumSize`.

### FR-VIEW-03 · Sidebar text size
- **Statement:** Settings > Appearance shall offer a sidebar text size of Small, Medium or Large (EN + VI). It shall
  scale, through named `SidebarTypography` tokens in the SwiftUI environment, the fonts and row heights of the file tree,
  the Changes list, the Find in Files results and the editor and terminal tab labels. Medium shall be the original look
  exactly. Every theme shall still pass the contrast guard, and at Large the Vietnamese labels shall not be clipped in
  the smallest window with the sidebar at its minimum width.
- **Rationale:** Charter 2 and 3.
- **Acceptance:** (1) Medium equals the original fonts and 24 / 28 / 22 / 26 pt rows; sizes grow Small → Large.
  (2) Measured Large widths of the Vietnamese labels plus their rows' fixed parts fit the measured sidebar row width.
  (3) Contrast guard unchanged and passing. (4) Renders at Small and Large.
- **Source:** `App/Constants/SidebarTypography.swift`, `App/Theme/EnvironmentValues+SidebarTypography.swift`,
  `App/Theme/AppThemeModifier.swift`, the row and tab views.
- **Verification hint:** `SidebarLargeTextLayoutTests.swift`; `UIContrastGuardTests.swift`; renders
  `FontSizeSnapshotTests.swift::workspaceAtSmallSidebarText`, `::workspaceAtLargeSidebarText`,
  `::largeSidebarTextAtTheMinimumWindowInVietnamese`, `::settingsAppearanceTab`.

---

## THEME — Themes and appearance

### FR-THEME-01 · Six built-in themes
- **Statement:** Kite shall ship six themes — Kite Sky (default), Graphite, Paper, Fern, Dusk, High Contrast — each a
  UI palette and a terminal palette with light and dark values. Every theme colour is an asset-catalog colorset in a
  namespaced folder `Themes/<Namespace>/`, generated from `docs/design/themes/themes.json` by
  `scripts/generate-theme-assets.py` (`make themes`); theme-independent tokens stay at the catalog root and a theme
  may override them (High Contrast's status colours). Theme names are localized (EN + VI, table `Themes`).
- **Rationale:** Supervisor charter step 13; `CLAUDE.md §4` (colours only in the asset catalog, light and dark); ADR 0024.
- **Acceptance:** (1) Every themed token resolves in every namespace in both appearances. (2) Every shared token is at
  the root. (3) The overrides are exactly High Contrast's. (4) Kite Sky equals the previous values except the
  approved status letters. (5) Names exist in both languages.
- **Source:** ADR 0024; DECISIONS 2026-10-30 "Themes: scope added; user decisions".
- **Verification hint:** `PaletteTests.swift::everyThemedTokenResolvesInTheThemeNamespace`,
  `::everySharedTokenIsAtTheRoot`, `::sharedOverridesAreExactlyHighContrastsBadgeColors`, `::tokenCountsMatchTheThemeData`;
  `KiteSkyTerminalPaletteTests.swift`; `ThemeLocalizationTests.swift::everyThemeHasItsNameInBothLanguages`.

### FR-THEME-02 · Contrast guard for every theme
- **Statement:** Every text, glyph and selection pair the UI draws, and every terminal colour, shall meet its WCAG
  threshold in every theme × appearance, with the same thresholds for all: UI text ≥ 4.5, non-text ≥ 3, terminal
  foreground and every ANSI colour ≥ 7, dim default foreground ≥ 4.5 dark / ≥ 3.0 light (approved exception), High
  Contrast UI text ≥ 7. The chrome drawn on the terminal surface passes for every (app theme, terminal theme) pair. A
  failing pair is fixed in the colours, never by changing a threshold.
- **Rationale:** `CLAUDE.md §4` (light and dark); NFR-UI contrast rules; brief 13.
- **Acceptance:** all pairs pass for 6 × 2 scopes and all 288 cross-theme pairs.
- **Source:** `AppTests/Support/UIContrastPairs.swift`, `SettingsContrastPairs.swift`, `TerminalContrastPairs.swift`,
  `CrossThemeTerminalPairs.swift`.
- **Verification hint:** `UIContrastGuardTests.swift::everyUIPairMeetsItsThreshold`, `::highContrastTextReachesSevenToOne`,
  `::everyCrossThemeTerminalSurfacePairMeetsItsThreshold`; `TerminalPaletteContrastTests.swift`.

### FR-THEME-03 · Theme changes apply live to every window
- **Statement:** When the app theme changes, Kite shall redraw every open window (project windows, Welcome, Settings)
  in the new theme at once, through the `palette` environment value and the window tint set at each window root, and
  shall not recreate any terminal view.
- **Rationale:** Supervisor charter step 13 ("changes apply live to every open project window and terminal").
- **Acceptance:** (1) Palette colours change with the theme. (2) A hosted window repaints in the new theme and keeps
  the same terminal view object. (3) Seen in the running app with several windows (manual).
- **Source:** `App/Theme/AppThemeModifier.swift`, `EnvironmentValues+Palette.swift`, `App/Constants/Palette.swift`.
- **Verification hint:** `PaletteThemeTests.swift::changingTheThemeChangesThePaletteColours`,
  `::paletteColoursAreTheThemesAssets`; `ThemeLiveSwitchTests.swift::switchingThemesRepaintsWithoutRecreatingTheTerminalView`.

### FR-THEME-04 · Terminal theme
- **Statement:** The terminals shall use the effective terminal theme (`terminal.theme` resolved against the app
  theme) for the panel's light or dark appearance, re-applied to every open session of every window when the app
  theme, the terminal theme or the appearance changes, and given to new tabs. The panel surround uses the terminal
  theme's background, so there is no seam; the tab strip keeps the app theme.
- **Rationale:** Brief 13 Round B item 4.
- **Acceptance:** (1) A theme change reaches every session of two windows. (2) A chosen terminal theme wins over the
  app theme. (3) The panel's appearance is used. (4) The surround follows the terminal theme.
- **Source:** `App/ViewModels/Terminal/Tabs/TerminalTabsViewModel.swift`, `App/Views/Terminal/TerminalPanelView.swift`.
- **Verification hint:** `TerminalLiveSettingsTests.swift::appThemeChangeReachesEveryOpenSessionOfEveryWindow`,
  `::chosenTerminalThemeWinsOverTheAppTheme`, `::themeChangeUsesThePanelsAppearance`;
  `ThemeLiveSwitchTests.swift::switchingThemesRepaintsWithoutRecreatingTheTerminalView`.

### FR-THEME-05 · App-wide appearance
- **Statement:** Kite shall apply `appearance.mode` app-wide (`NSApp.appearance` = nil / aqua / darkAqua) at launch and
  on every change. Under `KITE_UNDER_TEST` the composition root does not change the test host's appearance.
- **Rationale:** Supervisor charter step 13.
- **Acceptance:** (1) The applier receives the stored value at launch and every change. (2) Each preference maps to its
  appearance. (3) Under tests the inert applier is used. (4) Every window switches in the running app (manual).
- **Source:** `App/Services/Settings/AppKitAppearanceApplier.swift`, `App/ViewModels/Settings/AppearanceSettingsViewModel.swift`.
- **Verification hint:** `AppearanceSettingsViewModelTests.swift::appearanceIsAppliedAtLaunchAndOnEveryChange`,
  `::appKitApplierMapsEachPreferenceToItsAppearance`, `::compositionRootUnderTestLeavesTheAppAppearanceAlone`.

---

## SEARCH — Quick Open and Find in Files

Added by the user on 2026-10-30 (DECISIONS "Scope added by the user: search"); step 19, ADR 0027. Services: CoreKit
`FileIndexing`, `ProjectFileEnumerating`, `ContentSearching` (report 19 rounds A–A2); App: report 19 round B.

### FR-SEARCH-01 · Quick Open finds files and folders by fuzzy name
- **Statement:** ⌘P (File > Open Quickly…) shall show a card at the top centre of the project window. Typing ranks the
  project's files and folders by fuzzy match on their relative path (contiguous runs, word starts and basename matches
  score higher); each row shows the real icon, the name and its folder with the matched characters highlighted.
  The row's relative path is its tooltip only while the name or the folder is cut (UX1-15).
  Each query change cancels the previous search; the first row is selected. An empty query lists the open editor
  tabs (strip order). "Indexing…" shows until the index is built, "No matches" for a query that found nothing.
- **Rationale:** User scope 2026-10-30.
- **Acceptance:** (1) Rows with highlights split between folder and name. (2) A stale search never replaces a newer
  one's rows. (3) Empty query → open tabs. (4) Indexing / No matches states.
- **Source:** `App/ViewModels/Search/QuickOpenViewModel.swift`, `App/Models/Search/QuickOpenRow.swift`, `App/Views/Search/QuickOpenOverlay.swift`.
- **Verification hint:** `ListRowTooltipTests.swift::aQuickOpenRowShowsThePathOnlyWhileANameOrFolderIsCut`,
  `::aRootLevelQuickOpenRowShowsNothingWhenWhole`; `QuickOpenViewModelTests.swift::queryShowsRowsWithHighlightsAndSelectsTheFirst`,
  `::staleSearchResultsAreDropped`, `::emptyQueryShowsTheOpenTabsOrNothing`,
  `::indexingThenNoMatchesThenResultsAfterTheIndexChanges`; `SearchPresentationTests.swift::quickOpenRowSplitsHighlightsBetweenFolderAndName`;
  render `s-quickopen-{light,dark}.png`.

### FR-SEARCH-02 · Quick Open keyboard and confirm
- **Statement:** ↑/↓ move the selection (clamped), Return opens a file like a tree click and reveals a folder in the
  tree (Files tab, parents expanded, row selected), Esc or a click outside dismisses.
- **Rationale:** User scope 2026-10-30.
- **Acceptance:** As stated.
- **Source:** `App/Views/Search/QuickOpenField.swift`, `App/ViewModels/Window/Workspace/WorkspaceViewModel+Search.swift`.
- **Verification hint:** `QuickOpenViewModelTests.swift::arrowsClampAtTheEndsAndANewQueryResetsTheSelection`,
  `::returnOnAFileOpensItAndDismisses`, `::returnOnAFolderRevealsIt`, `::escapeDismissesWithoutOpening`,
  `::fieldCommandsMoveConfirmAndDismiss`; `WorkspaceSearchTests.swift::quickOpenFileOpensLikeATreeClickAndFolderRevealsInTheTree`.
  Not live-checked: keys and click-outside in a real window.

### FR-SEARCH-03 · Quick Open index lifecycle
- **Statement:** Each workspace owns one index, installed after the tree's first listing (git `ls-files` source when
  git is available), built in a `.utility` task with the tree's hidden / .gitignore toggles, rebuilt when a toggle
  changes, and updated by every file system event. Failures show in the error banner.
- **Rationale:** Brief 19 design choice; CLAUDE.md §7 (no main-thread work, launch < 1 s).
- **Acceptance:** As stated; `make perf-launch` < 1 s.
- **Source:** `App/ViewModels/Search/ProjectIndexController.swift`, `WorkspaceViewModel+Search.swift`, `App/Composition/AppEnvironment.swift`.
- **Verification hint:** `WorkspaceSearchTests.swift::indexIsBuiltAfterTheFirstListingWithTheTreeToggles`,
  `::fileEventsAreForwardedToTheIndex`, `::toggleChangeRebuildsWithTheNewOptions`, `::rebuildFailureShowsInTheBanner`;
  `make perf-launch` (report 19 round B).

### FR-SEARCH-04 · Find in Files query and options
- **Statement:** ⇧⌘F (Edit > Find in Files…) shall open the Find in Files popup (FR-SEARCH-14) and focus its query
  field. The
  query is searched with Match Case, Match Whole Word and Use Regular Expression toggles and optional comma-separated
  include / exclude globs; typing is debounced (`Timing.findInFilesDebounce`, 150 ms since UX1-19), each change
  cancels the previous search and shows "Searching…" at once (through the debounce), Return searches at once. Ignored
  and hidden files follow the tree's toggles.
- **Rationale:** User scope 2026-10-30; UX1-19 (Supervisor decision 2026-11-15: 150 ms, "searching" at once).
- **Acceptance:** As stated.
- **Source:** `App/ViewModels/Search/FindInFilesViewModel.swift`, `App/Views/Search/FindInFilesPopup.swift`, `FindQueryBar.swift`.
- **Verification hint:** `FindInFilesViewModelTests.swift::typingIsDebouncedIntoOneSearch`,
  `::aNewChangeCancelsTheRunningSearch`, `::optionsAndScopeAreMappedToTheQuery`, `::returnSearchesWithoutWaitingForTheDebounce`;
  `WorkspaceSearchTests.swift::findScopeFollowsTheTreeToggles`, `::findInFilesCommandOpensThePopupAndRequestsFocus`;
  `FindInFilesLatencyTests.swift` (all, UX1-19).

### FR-SEARCH-05 · Find in Files searcher
- **Statement:** Inside a git repository Find in Files shall use `git grep` (machine-readable flags, CLAUDE.md §5
  environment); in a plain folder a FileManager walk (byte limit per file, binaries skipped). An invalid regular
  expression shows under the field; other failures show in the error banner.
  - **Never read:** `.env` files (`.env`, `.env.*`, `*.env`), anything inside a `.ssh` folder and keychains
    (`*.keychain`, `*.keychain-db`), whatever the toggles and even when the file is open in the editor; hidden files
    only with the tree's "show hidden files" on (`ProjectPathRules.isSensitive` / `isHidden`; git gets exclude
    pathspecs so it never opens them, the walk skips them before reading; NFR-SEC-03).
  - **Output bound:** at most `GitKitLimits.grepMaxOutputBytes` (8 MiB) of `git grep` output is held; then git is
    stopped and the result shows the "Showing first N results" notice even when fewer lines were kept.
  - **Unicode case:** git runs under `LC_ALL=C`, where `-i` folds ASCII only. A literal (non-regex),
    case-insensitive query with a non-ASCII character is therefore rewritten into an ERE of alternation groups of each
    character's case variants in NFC and NFD (`đường` finds `Đường`, `ĐƯỜNG` and NFD text; `straße` finds `STRASSE`
    and `strasse`). Match Whole Word for such a query uses Unicode word boundaries. Known limitations: text that mixes
    composed and decomposed marks inside one character is not matched; `ß` does not match the capital `ẞ`.
    **A case-insensitive regular expression is ASCII-only inside a repository** (the regex toggle's help says so); in a
    plain folder it uses ICU's full Unicode folding.
- **Rationale:** Brief 19; CLAUDE.md §5; review 24 findings R2, R3, R4 (Supervisor decisions 2026-10-30).
- **Acceptance:** As stated.
- **Source:** `Packages/GitKit/Sources/GitKit/GitGrepContentSearcher.swift`,
  `Packages/FileSystemKit/Sources/FileSystemKit/FileManagerContentSearcher.swift`, `WorkspaceViewModel+Search.swift`.
- **Verification hint:** `WorkspaceSearchTests.swift::findUsesGitGrepInARepositoryAndTheWalkOtherwise`;
  `FindInFilesViewModelTests.swift::invalidPatternShowsInlineAndOtherErrorsGoToTheBanner`; the GitKit / FileSystemKit
  searcher tests of report 19 round A; `GitGrepUnicodeCaseTests.swift` (all), `CaseInsensitiveLiteralTests.swift` (all),
  `GitGrepSearchBoundsTests.swift` (all), `GitSearchParserTests.swift::grepTruncatedOutputDropsOnlyTheIncompleteLastRecord`,
  ProcessKit `FoundationProcessRunnerOutputLimitTests.swift` (all),
  `SearchLocalizationTests.swift::regexHelpSaysCaseInsensitiveRegexIsASCIIOnlyInARepository`.

### FR-SEARCH-06 · Grouped results and caps
- **Statement:** Results shall be grouped by file (header: icon, name, folder, count; rows: line number and the line's
  snippet with every match highlighted, long lines cut around the first match). At most
  `Limits.findInFilesResultLimit` lines are kept with a "Showing first N results" notice; a file that reached the
  searcher's per-file cap says "First N matches in this file".
- **Rationale:** Brief 19.
- **Acceptance:** As stated.
- **Source:** `App/Models/Search/FindInFiles/FindResultGroup.swift`, `SearchSnippet.swift`, `App/Views/Search/FindResultsList.swift`;
  `ContentSearchResult.cappedFiles` (CoreKit).
- **Verification hint:** `FindInFilesViewModelTests.swift::resultsAreGroupedWithTheCapNoticeAndTruncation`;
  `SearchPresentationTests.swift::resultsAreGroupedByFileInOrderWithTheirCap`, `::snippetCutsALongLineAroundTheFirstMatch`;
  `SearchSupportTests.swift::collectorReportsFilesThatReachThePerFileLimit`;
  `GitGrepContentSearcherTests.swift::filesThatReachTheMaxCountAreReportedAsCapped`; render `s-find-{light,dark}.png`.

### FR-SEARCH-07 · Open a result at its match
- **Statement:** A click on a result line shall open its file (like a tree click) with the line's first match
  selected; UTF-16 positions from the searchers are converted to characters.
- **Rationale:** Brief 19; one open entry point (`WorkspaceViewModel.open(url:line:column:length:)`, FR-EDIT-21).
- **Acceptance:** As stated, including emoji / combining marks before the match.
- **Source:** `App/Models/Search/CharacterColumn.swift`, `FindInFilesViewModel.open(_:)`.
- **Verification hint:** `CharacterColumnTests.swift` (all); `FindInFilesViewModelTests.swift::clickOpensAtTheFirstMatchInCharacters`;
  `WorkspaceSearchTests.swift::findClickOpensTheFileAtTheConvertedLocation`.

### FR-SEARCH-08 · ⌘P and ⇧⌘F
- **Statement:** Go to File (Open Quickly…: ⌘P in Kite classic, ⇧⌘O in JetBrains; SwiftUI's Print… on ⌘P is
  replaced, so one Go to File item exists, File menu) and ⇧⌘F (Find in Files…, Edit menu) are in `ShortcutRegistry`,
  enabled only in a project window, and never reach the terminal's shell.
- **Rationale:** Brief 19.
- **Acceptance:** As stated; strings EN + VI.
- **Source:** `App/Commands/SearchCommands.swift`, `App/Shortcuts/ShortcutRegistry.swift`, `App/Resources/Search.xcstrings`.
- **Verification hint:** `ShortcutRegistryTests.swift::searchShortcutsAreUnique`; `SearchMenuTests.swift` (both);
  `TerminalMenuKeyEquivalentTests.swift::terminalViewDeclinesMenuKeyEquivalents`; `SearchLocalizationTests.swift` (all).
  Not live-checked: the keys typed in a real window.

### FR-SEARCH-09 · Search Everywhere card, tabs and keys
- **Statement:** Search Everywhere shall be one card (Quick Open's card, scrim and theme tokens) with one field and the
  tabs All / Files / Actions / Settings. Go to File opens it on Files, Find Action (⇧⌘A J / ⇧⌘P C, File menu) on
  Actions, double-⇧ on All. Files is Quick Open (same index, async search, rows); an empty query lists the open tabs
  most recently used first. ↑/↓ move, Return runs, Tab / ⇧Tab switch tabs (wrapping) [design choice: IntelliJ's
  keys], Esc closes and gives the keyboard back to the view that had it. A click outside the card only closes it (the
  centred cards are modal, UX1-05); from the moment the card is dismissed, also by Esc, its scrim takes no click while
  the card fades out (UX1-06). All groups the kinds under headers
  (`Limits.searchEverywhereAllTabRowsPerKind` each) and, for a query that is not blank, ends with a "Find in Files:
  <query>" row (also under "No matches"); running it closes the card and opens the Find in Files popup searching the
  query (FR-SEARCH-14).
- **Rationale:** Brief 25 round C item 2; one card, not two [design choice]; round C2b item 3 (text-search hand-off).
- **Acceptance:** As stated; strings EN + VI.
- **Source:** `App/ViewModels/Search/SearchEverywhereViewModel*.swift`, `App/Views/Search/SearchEverywhere*.swift`,
  `App/Commands/SearchCommands.swift`, `App/Views/Search/QuickOpenField.swift`.
- **Verification hint:** `SearchEverywhereViewModelTests.swift` (all, incl. `findInFilesRowIsAllsLastRowAndRunsTheHandOff`);
  `FindInFilesPopupWorkspaceTests.swift::searchEverywheresFindInFilesRowOpensThePopupWithTheQuery`;
  `KeymapMenuLiveTests+SearchEverywhere.swift::goToFileAndFindActionCarryThePresetKeys`;
  `KeymapKeyDispatchTests.swift::menuKeysWithTerminalFocusRunTheMenuAndSendNoBytes` (⇧⌘A / ⇧⌘P);
  `QuickOpenScrimClickTests.swift`, `QuickOpenTopRowHitTests.swift` (card opened as Go to File);
  `PopupClickThroughTests.swift::theScrimIsInertWhileTheDismissedCardFadesOut`, `PopupScrimClickRouteTests.swift`;
  renders `k-se-all-*`.

### FR-SEARCH-10 · Double-⇧
- **Statement:** Two Shift taps (Shift down and up with no other key or modifier between, each shorter than
  `Timing.doubleShiftInterval`, the second starting within it) shall open Search Everywhere on All in the key project
  window, also with the terminal focused, and never while an app-modal window runs, the key window has a sheet, or the
  key window is not a project window. Detection is the app's one event monitor, observe-only (ADR 0034).
- **Rationale:** Brief 25 round C item 1.
- **Acceptance:** As stated; the events reach the focused view unchanged (the shell gets no bytes from Shift).
- **Source:** `App/Models/Search/DoubleShiftDetector.swift`, `App/Services/Search/DoubleShiftMonitor.swift`,
  `App/Commands/SearchEverywhereOpener.swift`, `App/KiteApp.swift`, `App/KiteAppDelegate.swift`.
- **Verification hint:** `DoubleShiftDetectorTests.swift` (all); `DoubleShiftMonitorTests.swift` (all).
  Not live-checked: real Shift presses.

### FR-SEARCH-11 · Actions from the main menu
- **Statement:** The Actions tab shall list every main-menu action with its key, read when the card opens; skipped:
  separators, submenu parents, hidden items and the hidden aliases (by identifier), items with a view, the Services
  menu, the system's own Edit items (Writing Tools, Start Dictation, Emoji & Symbols, by action selector, UX2-31), the
  Window menu's window list and Search Everywhere's own items. A disabled action's icon, title and key take the
  disabled text colour with an "Unavailable" hint, the selected row stays at full contrast, and it does not run.
  Running one closes the card and performs the item, found again by its title path, on the window that was key; it is
  remembered as recent for this app run.
- **Rationale:** Brief 25 round C item 2; SwiftUI replaces menu items when it updates a menu.
- **Acceptance:** As stated.
- **Source:** `App/Services/Search/MainMenuActionProvider.swift`, `App/ViewModels/Search/SearchEverywhereContext.swift`.
- **Verification hint:** `MainMenuActionProviderTests.swift` (all); `MainMenuSystemItemsTests.swift` (all, UX2-31);
  `KeymapMenuLiveTests+SearchEverywhere.swift::anActionRunsItsRealItemAfterSwiftUIReplacedIt`;
  `SearchEverywhereViewModelTests.swift::runningAnActionClosesFirstThenRunsAndRemembersIt`, `::aDisabledActionDoesNotRun`;
  render `k-se-actions-*`. Not live-checked: an action run on a real key project window.

### FR-SEARCH-12 · Settings entries
- **Statement:** The Settings tab shall list a catalog of Settings controls (`SettingsControl`: tab, EN/VI label,
  keywords); choosing one opens the Settings window on that tab and asks the control to take focus
  (`SettingsNavigationViewModel`, which `SettingsView` shows).
- **Rationale:** Brief 25 round C item 2.
- **Acceptance:** As stated.
- **Source:** `App/Models/Settings/SettingsControl.swift`, `App/ViewModels/Settings/SettingsNavigationViewModel.swift`,
  `App/Views/Settings/Controls/SettingsControlFocusModifier.swift`, `App/Views/Settings/SettingsView.swift`.
- **Verification hint:** `SearchEverywhereViewModelTests.swift::aSettingsRowOpensSettingsOnTheControl`;
  `SearchEverywhereRankingTests.swift::settingsMatchTheLabelFirstThenTheKeywords`. Not verified: the Settings window
  opening and the control taking focus in a real window.

### FR-SEARCH-13 · Query syntax and ranking
- **Statement:** `>` as the first character shall switch to Actions (consumed); `name:N` / `name:N:C` on Files / All
  shall open the chosen file at that line (column). Names are ranked fuzzily with Quick Open's matcher; an action or
  setting whose match has more than `Limits.searchEverywhereMaxMidWordRuns` (1) runs starting inside a word is dropped
  (UX2-31: "view" no longer lists "Move Line Down"); an empty query lists recent items first (recent files; actions run
  this app run).
- **Rationale:** Brief 25 round C item 2.
- **Acceptance:** As stated.
- **Source:** `App/Models/Search/SearchEverywhere/SearchEverywhereQuery.swift`, `App/Models/Search/SearchEverywhere/SearchEverywhereRanking.swift`.
- **Verification hint:** `SearchEverywhereQueryTests.swift` (all); `SearchEverywhereRankingTests.swift` (all);
  `SearchEverywhereScatterTests.swift` (all, UX2-31);
  `SearchEverywhereViewModelTests.swift::nameColonLineOpensTheFileAtThatLine`, `::aLeadingGreaterThanSwitchesToActionsAndIsConsumed`.

### FR-SEARCH-14 · Find in Files popup
- **Statement:** Find in Files shall be a JetBrains-style popup centred over the project window on the Quick Open card
  chrome (scrim, theme tokens), `Layout` fractions of the window with a minimum: the query field with its three
  toggles (regex is ".*", UX2-32) and the include / exclude globs (led by a + and a − glyph, UX2-32) on top, the
  results grouped by file in the middle (with no result line, the preview pane stays blank, UX2-33), and a read-only
  preview
  of the selected match with the theme's syntax colours at the bottom (whole lines filling the pane, the match line
  centred; files the search would not read are never previewed; the editor's size limits apply; nothing is written).
  ⇧⌘F, View → Tool Windows → Search (⌘3, a plain item without a check mark) and Search Everywhere's "Find in Files: …"
  row open it on the key project window with the query focused (no editor-selection prefill: the previous Find in
  Files had none). ↑/↓ move over the result lines, Return opens the selected line at its match and closes, ⌘↩ / ⇧↩
  open it and keep the popup open, Esc or a click outside closes it and gives the keyboard back to the view that had
  it. The query, options and globs stay across openings of the same window (in memory). The popup and the other cards
  (Search Everywhere, Recent Files, Go to Line) close each other. The sidebar has no Search segment.
- **Rationale:** User request 2026-11-05 (brief 25 round C2): search as its own popup.
- **Acceptance:** As stated; strings EN + VI; light and dark.
- **Source:** `App/Views/Search/FindInFilesPopup.swift`, `FindPreview*.swift`, `FocusRestoringAnchor*.swift`,
  `App/ViewModels/Search/FindInFilesPopupViewModel.swift`, `FindPreviewViewModel.swift`, `FindInFilesViewModel+Selection.swift`,
  `WorkspaceViewModel+Search.swift`, `App/Views/Window/ProjectWindowContent.swift`, `App/Commands/ToolWindowCommands.swift`;
  ADR 0034.
- **Verification hint:** `FindInFilesPopupWorkspaceTests.swift` (all); `FindInFilesPopupKeyTests.swift` (all);
  `FindFilterGlyphsTests.swift` (all, UX2-32, UX2-33);
  `ToolWindowsFocusTests.swift::findInFilesFocusesThePopupQueryAndEscapeRestoresThePreviousFocus`;
  `FindResultSelectionTests.swift`, `FindPreviewExcerptTests.swift`, `FindPreviewWindowTests.swift`,
  `FindPreviewViewModelTests.swift`, `FindPopupGeometryTests.swift` (all); `KeymapMenuLiveTests+ToolWindows.swift::
  toolWindowItemsCarryThePresetKeysAndSwitchLive` (⌘3 Search item); renders `k-fif-popup-{light,dark}.png`,
  `k-fif-popup-min-{light,dark}.png`. Not live-checked: real keys, VoiceOver.

---

## RUN — Run and problems

Step 47 (2026-11-20, plan `docs/slp/reports/S47-plan.md`). Packages (Peer 1, FR-RUN-01 to 04): CoreKit models and
the protocols `ProjectTaskDetecting` and `BuildProblemParsing`; FileSystemKit `ProjectTaskDetector`; ProcessKit
`BuildOutputProblemParser`. App (Peer 2, FR-RUN-05 to 10): the Run sidebar segment, running a task in the terminal,
the Problems list, re-detection (UI states: `05-ui-states.md` §4.3a).

### FR-RUN-01 · Task detection sources and rules
- **Statement:** Task detection shall list, in this order: (1) the targets of the first of `GNUmakefile`, `makefile`,
  `Makefile` at the project root (make's order): rule lines `name[ name…]:` or `name::` that are not tab-indented,
  with `\` continuations joined, skipping variable assignments (`=`, `:=`, `::=`, `?=`, `+=`, `!=` before the colon or
  right after it), pattern rules (`%`), computed names (`$`), special targets (leading `.`), `define … endef` blocks,
  recipe lines and directives; duplicates collapse to the first place; a `## text` comment on the rule line is the
  description; `include` is not followed; command `make <target>`. (2) The `scripts` of the root `package.json` in file
  order (validity from `JSONSerialization`; non-string values skipped), run by the manager its lockfile names
  (`pnpm-lock.yaml` → pnpm, `yarn.lock` → yarn, `bun.lock` / `bun.lockb` → bun, else npm; that order when several
  exist); command `<manager> run <script>`. (3) For every `Package.swift` at the root and up to
  `FileSystemLimits.swiftPackageSearchDepth` (2) folder levels below it (never in hidden folders, `.build`,
  `node_modules` or symlinked folders; sorted by relative path): `swift build` and `swift test`, with
  `--package-path <folder>` below the root, all run from the root. Every typed word is quoted with `ShellWord`; a name
  or path it refuses (and a Makefile target outside `[A-Za-z0-9_][A-Za-z0-9_.+/-]*`) is skipped and only counted in
  the log. One unreadable, oversize (`FileSystemLimits.projectTaskManifestMaxBytes`, 1 MiB) or invalid manifest is
  one `ProjectTaskSourceFailure` (`ProjectTaskError`, EN + VI) and never hides the other manifests' tasks.
- **Rationale:** Roadmap step 47 (run the project's own tasks from Kite).
- **Acceptance:** (1) Every Makefile rule above, incl. continuation, `define`, `::`, assignments that look like rules,
  `.PHONY`, `%`, `$(X)`, duplicates, descriptions, a tab recipe line with a colon, unicode and escaped-space names.
  (2) Script order, non-string values, each lockfile and several lockfiles, invalid JSON as a failure while Makefile
  tasks still come. (3) Packages at depth 0/1/2 found and 3 not; `.build`, `node_modules`, hidden and symlinked
  folders skipped. (4) Oversize manifest → `.tooLarge`.
- **Source:** `Packages/FileSystemKit/Sources/FileSystemKit/ProjectTaskDetector.swift`, `MakefileTargetParser.swift`,
  `PackageScriptsParser.swift`, `PackageScriptKeyScanner.swift`, `SwiftPackageLocator.swift`; CoreKit `ProjectTask*.swift`,
  `PackageManager.swift`.
- **Verification hint:** `MakefileTargetParserTests.swift` (all), `PackageScriptsParserTests.swift` (all),
  `SwiftPackageLocatorTests.swift` (all), `ProjectTaskDetectorTests.swift` (all),
  `ProjectTaskErrorLocalizationTests.swift` (all), `ProjectTaskModelTests.swift::idIsStableAndSeparatesKindFolderAndName`.

### FR-RUN-02 · Detection never runs the project
- **Statement:** Task detection shall only list folders and read manifest files (each read capped); it shall never run
  `make`, `npm`, `swift` or any other process, and it shall not read `Package.swift` contents.
- **Rationale:** Opening a project must not execute its code (security; CLAUDE.md §6).
- **Acceptance:** (1) Detecting a Makefile and `package.json` whose recipes would create files leaves the folder
  unchanged. (2) The detector and its parsers have no `ProcessRunner` dependency.
- **Source:** `ProjectTaskDetector.swift` (no ProcessKit import; FileSystemKit does not depend on ProcessKit).
- **Verification hint:** `ProjectTaskDetectorTests.swift::detectionNeverRunsTheProject`; code review of
  `Packages/FileSystemKit/Package.swift` (CoreKit is its only dependency).

### FR-RUN-03 · Problem formats
- **Statement:** `BuildOutputProblemParser` shall turn command output into problems (path as printed, 1-based line,
  optional column, severity, message, optional code) from: swiftc / clang / gcc
  `path:line[:col]: (fatal error|error|warning|note|remark): message` (`fatal error` → error, `remark` → note); tsc
  `path(line,col): error|warning TSnnnn: message` and pretty `path:line:col - error|warning TSnnnn: message`; eslint
  stylish (a header line naming the file, which holds a `/` as eslint prints absolute paths, then indented `line:col  error|warning  message  rule-id` rows until a blank
  or `✖` summary line), eslint unix `path:line:col: message [Error/rule]` and eslint compact
  `path: line N, col M, Error - message (rule)`. Paths may hold spaces and unicode. Lines that match nothing are
  ignored: no problem without a path.
- **Rationale:** Roadmap step 47 (Problems list after a run).
- **Acceptance:** A real-looking sample of every format parses to the exact problems; lines without a location
  (`error: …`, `ld: warning: …`, `make: ***`) give none.
- **Source:** `Packages/ProcessKit/Sources/ProcessKit/BuildOutputProblemParser.swift`, `CompilerDiagnosticLineParser.swift`,
  `TypeScriptDiagnosticLineParser.swift`, `ESLintLineParser.swift`, `DiagnosticText.swift`; CoreKit `BuildProblem*.swift`.
- **Verification hint:** `BuildOutputProblemParserTests.swift` (all).

### FR-RUN-04 · Problem limits, duplicates and escapes
- **Statement:** Terminal escapes (CSI incl. SGR colours, C1 CSI, OSC incl. hyperlinks, short `ESC` sequences) shall be
  stripped before a line is parsed. Duplicates (same path, line, column, severity and message) collapse to the first;
  order is kept. At most `ProcessKitLimits.maxBuildProblems` (500) distinct problems are listed and the rest counted
  in `omittedCount`. Lines longer than `ProcessKitLimits.buildOutputMaxLineBytes` (16 KiB) are skipped; output past
  `ProcessKitLimits.buildOutputMaxBytes` (16 MiB) is not parsed. Work per line is linear in its length (no regular
  expressions).
- **Rationale:** Build output can be huge and coloured; the list must stay bounded and fast.
- **Acceptance:** (1) ANSI-coloured and hyperlinked input parses like plain text. (2) Duplicates collapse. (3) Cap and
  `omittedCount`. (4) A long line is skipped; output past the byte cap gives no problems. (5) A 20 000-line mixed output
  parses with exact counts.
- **Source:** `BuildOutputProblemParser.swift`, `TerminalEscapeStripper.swift`, `BuildProblemCollector.swift`,
  `ProcessKitLimits.swift`.
- **Verification hint:** `BuildOutputProblemLimitsTests.swift` (all);
  `BuildOutputProblemParserTests.swift::coloursAndHyperlinksAreStrippedFirst`, `::tscPrettyFormatWithColours`.

### FR-RUN-05 · Run segment and task list
- **Statement:** The sidebar shall have a third segment, **Run**, after Files and Changes (`SidebarTab.run`,
  `ToolWindow.run`; PO-approved 2026-11-20): its navigator chip (`play` / `play.fill`) keeps the regular / compact
  `ViewThatFits` row and fits at every text size and the minimum sidebar width. Its list shows **Tasks** (header with
  the task count and a refresh button) grouped Make / Scripts / Swift in the detector's order, empty groups omitted;
  a row shows the group glyph, the name, the description or else the command line (one line, cut at its end) and a
  Run button on hover and on the focused selection; the command line is the row's help. States: loading (first
  detection only; a refresh keeps the list), empty ("No tasks found in Makefile, package.json or Package.swift."),
  each failed manifest inline with its readable `ProjectTaskError` message beside the other manifests' tasks.
  Detection runs off the main actor. A persisted `AppSettings.sidebarToolWindow` of an earlier version ("files",
  "changes") reads unchanged. Strings EN + VI (table `Run`).
- **Rationale:** Roadmap step 47; one persistent place for tasks and problems (DECISIONS 2026-11-20 S47).
- **Acceptance:** (1) Three chips, Files / Changes / Run, fitting at every size, both languages, default and minimum
  sidebar width. (2) Grouping and order. (3) Loading, empty, failure states. (4) Old stored values read unchanged.
  (5) Every `Run` key resolves in EN and VI.
- **Source:** `App/Views/Run/RunPanelView.swift`, `RunTasksSection.swift`, `RunTaskRowView.swift`, `RunGroupHeaderView.swift`,
  `RunNoteRow.swift`; `App/ViewModels/Run/RunPanelViewModel.swift`; `App/Models/Window/SidebarTab.swift`, `ToolWindow.swift`,
  `SidebarNavigatorItem.swift`, `RunTaskSection.swift`, `RunText.swift`; `App/Resources/Run.xcstrings`.
- **Verification hint:** `RunPanelDetectionTests.swift` (all); `SidebarNavigatorFitTests.swift` (all);
  `SidebarNavigatorTests.swift` (all); `UserDefaultsSettingsStoreTests.swift::storedSidebarTabsOfEarlierVersionsReadUnchanged`;
  `RunLocalizationTests.swift` (all); snapshots `RunPanelSnapshotTests` (`s47-run-tasks|empty|failure-*`).

### FR-RUN-06 · Running a task, its end and Run Again
- **Statement:** Run (the row's button, a double click, Return) shall open a terminal tab of the workspace's panel in
  the task's folder (`ProjectTask.folder` under the project root), named after the task (custom tab name), whose
  startup command is the task's command line, and show and focus the terminal panel (the Run button keeps no focus).
  `RunTaskTracker` chains the session's `onShellCommand`, `onShellIntegrationStatusChange` and `onExit` after the
  handlers set before (command history, tab status, agent state), which still run first. The first finished command
  whose text (trimmed) equals the line ends the run: exit 0 → Succeeded, else Failed (exit N); its
  `lastCommandOutput()` is parsed off the main actor into the Problems list, replacing the previous run's. A command
  still running when the shell ended, the shell's end, or the run tab closed → "Ended without a result". Another
  command does not end the run. Several runs: the Problems list follows the latest started run. **Run Again** (the
  Problems header) types the line in the run tab (`typeLine`) while `foregroundActivity()` is `.idle`, else (busy,
  closed or ended tab) opens a new run tab. While a branch switch runs, a run waits for it like ⌘T (UX1-18).
- **Rationale:** Charter: tasks run in the existing terminal, problems come from that tab's output; DECISIONS S47
  (Run Again reuses the idle tab).
- **Acceptance:** (1) Tab, folder (nested package too), name, startup command, panel shown and focus requested.
  (2) History still recorded. (3) Matching vs other command; exit 0 / non-zero. (4) Next run clears and replaces the
  problems; an older run's end is ignored. (5) Run Again idle → `typeLine` in the same tab; busy → new tab. (6) Tab
  closed and shell ended mid-run.
- **Source:** `App/ViewModels/Run/RunPanelViewModel+Run.swift`, `App/Services/Run/RunTaskTracker.swift`,
  `App/ViewModels/Window/Workspace/WorkspaceViewModel+Run.swift`, `App/Models/Run/RunRecord.swift`, `RunState.swift`.
- **Verification hint:** `RunPanelRunTests.swift` (all), `RunTaskTrackerTests.swift` (all),
  `RunPanelProblemsTests.swift::returnOnATaskRowRunsIt`; snapshot `s47-run-running-*`.

### FR-RUN-07 · Without shell integration: Read Output
- **Statement:** When the run tab's `shellIntegrationStatus` is `.off`, `.unavailable` or `.unsupportedShell`, or stays
  `.waiting` for `Timing.runShellIntegrationGrace` (3 s), the Problems section shall say that automatic problems need
  shell integration (zsh) and offer **Read Output**, which parses the run tab's `scrollbackText` (the newest
  `Limits.problemScanLines` lines, at most `Limits.problemScanBytes`) off the main actor; the state then reads "Read
  from the output" and a late command end does not replace that list. A status that becomes `.active` hides the note.
- **Rationale:** DECISIONS S47 (Q3): other shells stay usable.
- **Acceptance:** Notice for `.off`; after the grace for `.waiting`; hidden again on `.active`; Read Output asks for the
  `Limits` caps and lists the parsed errors and warnings.
- **Source:** `RunPanelViewModel+Run.swift` (`lacksIntegration`, grace), `RunPanelViewModel+Problems.swift`
  (`readOutput`), `App/Views/Run/RunProblemsSection.swift`, `App/Constants/Limits+Run.swift`, `Timing+Run.swift`.
- **Verification hint:** `RunPanelProblemsTests.swift`: `withoutShellIntegrationReadOutputParsesTheScrollback`,
  `aShellStillWaitingAfterTheGraceNeedsIntegration`, `aShellThatBecameActiveNeedsNoReadOutput`; snapshot
  `s47-run-noIntegration-*`.

### FR-RUN-08 · Problems list and opening a problem
- **Statement:** The Problems section shall show a summary (task name, state, "Errors: N, warnings: M", "N more not
  shown" when `omittedCount > 0`) and one row per problem: severity glyph in semantic colours (error `systemRed`,
  warning `systemOrange`, note secondary), file name and `line:col`, the message on one line cut at its end; the help
  holds the full message and the project-relative path. Paths are resolved off the main actor
  (`ProblemLocationResolver`): absolute as printed; relative against the run folder, then the project root; links
  followed; only an existing regular file inside the project opens. A click or Return on a resolved row opens it at its
  line and column through `WorkspaceViewModel.open(url:line:column:)` (the Find in Files and terminal ⌘-click route);
  an unresolved row is dimmed, its help says why (missing, outside the project, not a regular file) and it opens
  nothing.
- **Rationale:** Charter: a click opens the file at file:line:col reusing the editor open route.
- **Acceptance:** (1) Resolution: absolute inside, relative to run folder, relative to project root, outside, missing,
  folder, link out. (2) The open receives the right file, line and column; an unresolved row opens nothing; the
  workspace's selection moves to the file. (3) Summary and help texts in EN and VI.
- **Source:** `App/Services/Run/ProblemLocationResolver.swift`, `App/ViewModels/Run/RunPanelViewModel+Problems.swift`,
  `App/Views/Run/RunProblemsSection.swift`, `RunProblemRowView.swift`, `App/Models/Run/RunProblemRow.swift`,
  `RunProblemList.swift`, `ProblemLocation.swift`, `ProblemUnresolvedReason.swift`, `RunText.swift`.
- **Verification hint:** `ProblemLocationResolverTests.swift` (all); `RunPanelProblemsTests.swift`:
  `aResolvedRowOpensItsFileAtItsLineAndColumn`, `aRowClickReachesTheWorkspacesOpenRoute`;
  `RunLocalizationTests.swift::theSummaryNamesTheTaskTheStateAndTheCounts`; snapshot `s47-run-problems-*`.

### FR-RUN-09 · Run tool window and keyboard
- **Statement:** View > Tool Windows > Run with ⌘4 in both presets (`ShortcutAction.showRunToolWindow`,
  `ShortcutRegistry`, Settings → Keymap) shall show and focus the Run segment, focus it, or hide it, like ⌘1 / ⌘2
  (`toggleToolWindow`); it carries a check mark while shown and passes the keymap conflict tests. In the Run list the
  arrows move the selection over task and problem rows; Return runs the selected task or opens the selected problem;
  Esc returns focus to the editor.
- **Rationale:** PO-approved placement (DECISIONS 2026-11-20 S47).
- **Acceptance:** (1) Both presets bind ⌘4; the conflict tests pass. (2) The menu item shows the key live in both
  presets. (3) Return on a task row runs it.
- **Source:** `App/Shortcuts/ShortcutAction.swift`, `ShortcutRegistry*.swift`, `App/Commands/ToolWindowCommands.swift`,
  `App/Views/Run/RunPanelView.swift`.
- **Verification hint:** `KeymapPresetTableTests.swift` (all), `KeymapConflictTests.swift` (all),
  `KeymapMenuLiveTests+ToolWindows.swift::toolWindowItemsCarryThePresetKeysAndSwitchLive`, `ToolWindowTests.swift`
  (all), `RunPanelProblemsTests.swift::returnOnATaskRowRunsIt`.

### FR-RUN-10 · Re-detection
- **Statement:** Tasks shall be detected again on the segment's first appearance (once), on its refresh button, and
  after a file event of the workspace's watcher that changed a manifest: the event names folders, so
  `RunManifestProbe` compares the stamps (modification date, size) of the manifest names in the event's folders (the
  root names in the root, `Package.swift` down to the locator's depth; hidden and `node_modules` folders skipped)
  with those taken at the last detection, after `Timing.runManifestDebounce` (500 ms) of quiet. A rescan event always
  re-detects; an event that changed no manifest, or one before the first appearance, is ignored. The manifest names
  come from the detector's parsers (`AppEnvironment.runManifestNames`).
- **Rationale:** The list follows edits to the Makefile or `package.json` without a manual refresh.
- **Acceptance:** (1) First appearance once, refresh again. (2) Two events, one detection after the debounce. (3) A
  README edit and a deep folder are ignored. (4) Added, edited and removed manifests are changes.
- **Source:** `App/Services/Run/RunManifestProbe.swift`, `App/ViewModels/Run/RunPanelViewModel.swift`,
  `App/ViewModels/Window/Workspace/WorkspaceViewModel+FileEvents.swift`, `App/Composition/AppEnvironment+Run.swift`.
- **Verification hint:** `RunPanelDetectionTests.swift` (all), `RunManifestProbeTests.swift` (all).

---

## KEY — Keyboard shortcuts

All shortcuts are defined in `App/Shortcuts/ShortcutRegistry.swift` as two presets (FR-KEY-09): **JetBrains (macOS)**
(`J`, the default) and **Kite classic** (`C`, the shortcuts before presets). The user picks one in Settings → Keymap
(FR-KEY-10). The table is the spec of both presets (step 25, brief `docs/slp/briefs/25-keymap-search-everywhere.md`);
"—" = unbound in that preset. Context: `G` global menu item, `E` handled only by the focused editor, `T` only by the
focused file tree, `X` a menu item enabled only while a terminal has focus (`ShortcutContext`). Search Everywhere (round C) is FR-SEARCH-09 to FR-SEARCH-13; the Find in Files
popup (round C2) is FR-SEARCH-14. The round-A2 actions are FR-EDIT-22 to 28; the
round-B tool windows are FR-KEY-13 / FR-KEY-14 and FR-LAY-07 / FR-LAY-08.

| Action (`ShortcutAction`) | J | C | Ctx | Note |
|---|---|---|---|---|
| Open Folder… (`openFolder`) | ⌘O | ⌘O | G | [design choice] IntelliJ's ⌘O is Go to Class; Kite has no symbols, so ⌘O stays Open Folder. FR-PRJ-01 |
| Open File… (`openFile`) | ⌥⌘O | ⌥⌘O | G | [design choice] File menu item right after Open Folder…; ⇧⌘O is JetBrains' Go to File, ⌥⌘O is free in both presets and not reserved. FR-PRJ-11 |
| New Terminal Tab (`newTerminalTab`) | ⌘T | ⌘T | G | FR-TERM-04 |
| New AI Session (`newAISession`) | ⇧⌘T | ⇧⌘T | G | File menu item right after New Terminal Tab, and the sparkle button right after "+": a new tab in the project root that types the AI command from Settings → General (empty = `claude`) at the shell's first prompt. Step 40, `docs/slp/reports/40-new-ai-session.md` |
| Command History… (`showCommandHistory`) | ⇧⌘H | ⇧⌘H | G | File menu item after the terminal items; the card of the project's remembered commands, ↩ puts one at the prompt without running it. Never ⌃R (the shell's own search) [design choice]. FR-TERM-21 |
| Previous / Next Prompt (`jumpToPreviousPrompt`, `jumpToNextPrompt`) | ⌘↑ / ⌘↓ | ⌘↑ / ⌘↓ | X | View menu items enabled only while a terminal has focus: the program never receives the keys; the editor keeps ⌘↑ / ⌘↓ (plan 49 §7.4) [requirement]. FR-TERM-22 |
| Clear Terminal (`clearTerminal`) | ⌘K | ⌘K | X | Edit menu item, as in Terminal.app; `.terminal` context like the prompt keys. FR-TERM-27 |
| Close tab (focus-routed ⌘W, `closeTerminalTab`) | ⌘W | ⌘W | G | routing as before (`CloseCommandRouter`), FR-TERM-06 |
| Reopen Closed Tab (`reopenClosedTab`) | ⌥⇧⌘T | ⌥⇧⌘T | G | File menu item right after Close Tab, and in the context menu of every tab strip; disabled while the project's list is empty. ⇧⌘T stays New AI Session; ⌥⌘T is the system Hide Toolbar [design choice, REOPENTAB]. FR-KEY-15 |
| Rename (tree, `renameItem`) | ⇧F6 | ↩ | T | [design choice] IntelliJ Rename is ⇧F6; under J Return does nothing new in the tree. FR-TREE-23 |
| Move to Trash (tree, `moveToTrash`, `moveToTrashAlternate`) | ⌘⌫, alt ⌫ | ⌘⌫ | T | [requirement] IntelliJ Delete; ⌫ handled by the tree only (`onKeyPress`), never a menu key |
| Save (`save`) | ⌘S | ⌘S | G | FR-KEY-06 |
| Find… (`find`) | ⌘F | ⌘F | G | FR-KEY-07 |
| Replace… (`replace`) | ⌘R | ⌥⌘F | G | C: Xcode's key [design choice]. FR-EDIT-22 |
| Find Next / Previous (`findNext`, `findPrevious`) | ⌘G / ⇧⌘G | ⌘G / ⇧⌘G | G | |
| Use Selection for Find (`useSelectionForFind`) | — | ⌘E | G | J: ⌘E is Recent Files |
| Recent Files (`recentFiles`) | ⌘E | — | G | C: ⌘E taken; reachable by menu and Search Everywhere [design choice]. FR-EDIT-28 |
| Go to Line… (`goToLine`) | ⌘L | ⌘L | G | FR-EDIT-23 |
| Next / Previous editor tab (`selectNextTab`, `selectPreviousTab`) | ⇧⌘] / ⇧⌘[ | same | G | FR-KEY-08 |
| Next / Previous tab alternates (`selectNextTabAlternate`, `selectPreviousTabAlternate`) | ⌃⇥ / ⌃⇧⇥ | same | E | FR-KEY-08 |
| Go to File (Quick Open, `quickOpen`) | ⇧⌘O | ⌘P | G | Search Everywhere's Files tab. FR-SEARCH-08, FR-SEARCH-09 |
| Find in Files (`findInFiles`) | ⇧⌘F | ⇧⌘F | G | Opens the popup. FR-SEARCH-08, FR-SEARCH-14 |
| Find Action (`findAction`) | ⇧⌘A | ⇧⌘P | G | C: VS Code command palette [design choice]. FR-SEARCH-09 |
| Search Everywhere | ⇧⇧ | ⇧⇧ | fixed | not a key equivalent: the double-⇧ monitor (`FixedShortcut.searchEverywhere`). FR-SEARCH-10 |
| Project tool window (Files, `showFilesToolWindow`) | ⌘1 | ⌘1 | G | C: Xcode navigator keys [design choice]. FR-KEY-13 |
| Changes tool window (`showChangesToolWindow`, `showChangesToolWindowAlternate`) | ⌘0, alt ⌘9 | ⌘2 | G | J: Commit ⌘0 / Git ⌘9 both open Changes; ⌘9 is a hidden alias (`ChangesToolWindowAlias`). FR-KEY-13 |
| Search tool window (`showSearchToolWindow`) | ⌘3 | ⌘3 | G | IntelliJ Find tool window; opens the Find in Files popup (round C2). FR-KEY-13, FR-SEARCH-14 |
| Run tool window (`showRunToolWindow`) | ⌘4 | ⌘4 | G | Step 47 (PO-approved): the Run segment's tasks and problems. FR-RUN-09 |
| Terminal tool window (`showTerminalToolWindow`) | ⌥F12 | ⌃` | G | C: VS Code [design choice]. FR-KEY-13 |
| Maximize Terminal (`toggleMaximizeTerminal`) | ⇧⌘' | ⇧⌘↩ | G | J: IntelliJ's Maximize Tool Window; C: free beside ⌘↩ (commit, Changes only) [design choice]. FR-LAY-09 |
| Bigger / alt / Smaller / Actual Size (`codeFontBigger`, `codeFontBiggerAlternate`, `codeFontSmaller`, `codeFontActualSize`) | ⌃⇧= / — / ⌃⇧- / ⌃⇧0 | ⌘+ / ⌘= / ⌘- / ⌘0 | G | [requirement] J moves zoom off ⌘0 (Changes); IntelliJ zooms with ⌃⇧= / ⌃⇧-. FR-VIEW-01 |
| Delete Line (`deleteLine`) | ⌘⌫ | — | E | C: ⌘⌫ keeps the system "delete to line start" in the editor [design choice]. FR-EDIT-26 |
| Toggle Line Comment (`toggleLineComment`) | ⌘/ | ⌘/ | G | FR-EDIT-24 |
| Duplicate Line or Selection (`duplicateLine`) | ⌘D | ⌘D | G | FR-EDIT-25 |
| Move Line Up / Down (`moveLineUp`, `moveLineDown`) | ⌥⇧↑ / ⌥⇧↓ | ⌥⌘[ / ⌥⌘] | G | C: Xcode [design choice]. FR-EDIT-27 |
| Select Next Occurrence (`selectNextOccurrence`) | ⌃G | ⌥⌘E | G | J: IntelliJ's Add Selection for Next Occurrence; C: Xcode's; ⌘D is Duplicate Line in both [design choice, step 44 Peer 3]. FR-EDIT-40 |
| Fold / Unfold (View menu, `foldRegion`, `unfoldRegion`) | ⌘- / ⌘= | ⌥⌘← / ⌥⌘→ | G | J: IntelliJ's Collapse / Expand (its ⌘+ without Shift), free as J zooms with ⌃⇧- / ⌃⇧=; C: Xcode's, as ⌘- / ⌘= are its code font keys [design choice, step 44 Peer 4]. FR-EDIT-41 |
| Fold All / Unfold All (View menu, `foldAll`, `unfoldAll`) | ⇧⌘- / ⇧⌘= | ⌥⇧⌘← / ⌥⇧⌘→ | G | J: IntelliJ's Collapse All / Expand All; C: Xcode's [design choice, step 44 Peer 4]. FR-EDIT-41 |
| Coordinator (Window menu, `openCoordinator`) | ⌃⌥⌘A | ⌃⌥⌘A | G | Step 52: opens the coordinator hub's project and its `claude --name agent-tong` tab; free in both presets, not reserved, no macOS default; enabled without a project window |
| Switch Project… (Window menu, `switchProject`) | ⌃⌘P | ⌃⌘P | G | Project quick switcher (`docs/design/project-switcher/spec.md`): free in both presets and in WebStorm's keymaps (brief 31); again closes the card |
| Go to Project 1…9 (Window menu, `goToProject1` … `goToProject9`) | ⌥⌘1 … ⌥⌘9 | ⌥⌘1 … ⌥⌘9 | G | Project rail (`docs/design/project-rail/spec.md` §4): the rail position, ⌥⌘9 the last project; added to both presets when main was merged into step 25 |
| Branches… (Git menu, `branches`) | ⌃⇧` | ⌃⇧` | G | IntelliJ's Branches…; toggles the branch popup (`docs/design/git/spec.md` §1) |
| Soft Wrap (View menu; no `ShortcutAction`) | — | — | G | Checkmark item without a default shortcut [design choice, step 44 Lead]; Search Everywhere's Actions list it from the menu. FR-EDIT-31 |
| Show Whitespace (View menu; no `ShortcutAction`) | — | — | G | Checkmark item without a default shortcut [design choice, step 44 Lead]; Search Everywhere's Actions list it from the menu. FR-EDIT-32 |
| Markdown Preview (`markdownPreview`) | ⇧⌘V | ⇧⌘V | G | VS Code's key; free in both presets (J: IntelliJ's Paste from History, which Kite lacks); disabled unless the active tab is Markdown [design choice, step 44 Peer 2]. FR-EDIT-35 |
| Check for Updates… (app menu; no `ShortcutAction`) | — | — | G | Right after About Kite, no default shortcut [brief N1b]; Search Everywhere's Actions list it from the menu. FR-SET-24 |
| Settings… | ⌘, | ⌘, | fixed | SwiftUI's Settings scene (`FixedShortcut.settings`) |

The ⌘⌫ pair under J (Move to Trash in the tree, Delete Line in the editor) is the only shared key; their contexts are
disjoint (FR-KEY-11).

### FR-KEY-01 · One registry, no conflicts
- **Statement:** Kite shall define every keyboard shortcut only in `ShortcutRegistry` (both presets). Menus and views
  read them from the current `Keymap`, and within a preset no two actions share a key combination in overlapping
  contexts (FR-KEY-11).
- **Rationale:** `CLAUDE.md §4`: "Keyboard shortcuts: defined in one `ShortcutRegistry`, not sprinkled across views".
- **Acceptance:** (1) Every `.keyboardShortcut(` call in `App/` takes a shortcut from the current `Keymap`. (2) The
  combinations are unique per preset except the documented ⌘⌫ pair. (3) Each converts to the matching SwiftUI
  `KeyboardShortcut`.
- **Source:** `CLAUDE.md §4`.
- **Verification hint:** `ShortcutRegistryTests.swift::noTwoActionsShareAKeyCombination`, `::convertsToSwiftUIKeyboardShortcut`;
  code review (grep `keyboardShortcut(` in `App/`).

### FR-KEY-02 · ⌘O Open Folder
- **Statement:** Kite shall bind ⌘O to Open Folder….
- **Rationale:** PROMPT "Scope — IN" 2.
- **Acceptance:** `shortcut(for: .openFolder)` is `o` + command.
- **Source:** PROMPT "Scope — IN" 2.
- **Verification hint:** `ShortcutRegistryTests.swift::commandOOpensFolder`.

### FR-KEY-03 · ⌘T New Terminal Tab
- **Statement:** Kite shall bind ⌘T to New Terminal Tab of the key project window, with exactly one ⌘T menu item.
  ⌘T is free because project windows disallow window tabbing (`tabbingMode = .disallowed`) and the Welcome window is
  a single `Window` scene.
- **Rationale:** PROMPT "Scope — IN" 5.
- **Acceptance:** `shortcut(for: .newTerminalTab)` is `t` + command; one ⌘T item in the menu.
- **Source:** PROMPT "Scope — IN" 5; `App/Commands/TerminalCommands.swift`.
- **Verification hint:** `ShortcutRegistryTests.swift::commandTOpensTerminalTab`; `TerminalMenuTests.swift::exactlyOneCommandTItem`.

### FR-KEY-04 · ⌘W routed close
- **Statement:** Kite shall bind ⌘W to one routed item that takes the key from the system Close item (see FR-TERM-06): it
  closes the terminal tab while the terminal has focus, the active editor tab while the editor has focus (label
  "Close Tab"; the next active tab's editor gets focus), otherwise the window (label "Close Window"). The item sits
  after File > New Item: on macOS 27 an item replacing `.saveItem` is never added and the system Close kept ⌘W
  (FIXBASICS, 2026-12-09: `TerminalMenuTests.commandWIsTheRoutedItemNotTheSystemClose`), declared after File >
  Move to Trash (`CloseCommands`). Because the hosted app still showed the item without its key, a local key monitor
  (`CloseKeyMonitor`, FIXBASICS3) closes the tab the router picks before the menu sees ⌘W and passes the key on when
  the route is the window (decision 2026-12-09 close-key-monitor; `CloseKeyMonitorTests`).
- **Rationale:** PROMPT "Scope — IN" 5; DECISIONS 2026-10-29 "Step 7c"; step 18 (editor tabs).
- **Acceptance:** `shortcut(for: .closeTerminalTab)` is `w` + command; exactly one ⌘W item in the menu; the routing
  table holds for every combination of terminal / editor focus, tabs and window.
- **Source:** PROMPT "Scope — IN" 5; DECISIONS 2026-10-29 "Step 7c terminal UI accepted";
  `App/Commands/CloseCommandRouter.swift`; `EditorTabsViewModel.isEditorFocused`.
- **Verification hint:** `ShortcutRegistryTests.swift::commandWClosesTerminalTab`; `TerminalMenuTests.swift::exactlyOneCommandWItem`;
  `CloseCommandRouterTests.swift` (all); `EditorTabsFocusTests.swift::focusedActiveEditorRoutesCommandWToTheTabWithTheCloseTabLabel`,
  `::editorLosingFocusRoutesCommandWAwayFromTheTab`, `::lateFocusLossOfAnotherTabsEditorIsIgnored`. Live ⌘W with
  the editor focused: not live-checked.

### FR-KEY-05 · Standard Edit shortcuts
- **Statement:** Kite shall keep the system Edit menu (Copy ⌘C, Paste ⌘V, Select All ⌘A) and route it to the
  focused terminal view. These are system items and are not declared in `ShortcutRegistry`.
- **Rationale:** PROMPT: "Copy/paste/select-all work".
- **Acceptance:** The terminal view responds to the standard edit selectors; live use works.
- **Source:** PROMPT "Scope — IN" 5; as built (no custom Edit commands in `App/Commands/`).
- **Verification hint:** `GridCopyTests.swift`; live: manual (pending).

### FR-KEY-06 · ⌘S Save
- **Statement:** Kite shall bind ⌘S to File > Save of the key project window's editor, with exactly one ⌘S menu item.
  The item is disabled unless the open document has unsaved changes and is writable (`EditorViewModel.canSave`).
- **Rationale:** User scope change 2026-10-30 (editor); the system Save item is gone (`TerminalCommands` replaces
  `.saveItem` with the routed ⌘W item), so `EditorCommands` adds Save after the New items.
- **Acceptance:** `shortcut(for: .save)` is `s` + command and unique; one ⌘S item, in the File menu before Close.
- **Source:** DECISIONS 2026-10-30 "Scope added by the user"; `App/Commands/EditorCommands.swift`.
- **Verification hint:** `ShortcutRegistryTests.swift::commandSSavesAndIsUnique`;
  `TerminalMenuTests.swift::exactlyOneCommandSItemBeforeClose`; live ⌘S (report 15 round D).

### FR-KEY-07 · ⌘F Find
- **Statement:** Kite shall bind ⌘F to Edit > Find…, which shows the find bar of the focused editor. SwiftUI's Edit
  menu has no Find item, so `EditorCommands` adds one (after the text-editing group) that sends the standard
  text-finder action to the key window's responder chain (`TextFinderCommand`). Disabled while no document is open.
- **Rationale:** User scope change 2026-10-30 (editor with find).
- **Acceptance:** `shortcut(for: .find)` is `f` + command and unique; one ⌘F item, in the Edit menu with Select All;
  with the editor focused it shows the find bar.
- **Source:** DECISIONS 2026-10-30; `App/Commands/EditorCommands.swift`, `App/Commands/TextFinderCommand.swift`.
- **Verification hint:** `ShortcutRegistryTests.swift::commandFFindsAndIsUnique`;
  `TerminalMenuTests.swift::exactlyOneCommandFItemInTheEditMenu`; `TextFinderCommandTests.swift::showsTheFindBarOfTheFocusedEditor`,
  `::doesNothingWithoutAnEditor`; live ⌘F (report 15 round D).

### FR-KEY-08 · Next / previous editor tab
- **Statement:** Kite shall bind ⇧⌘] / ⇧⌘[ (Window > Show Next / Previous Tab) and ⌃Tab / ⌃⇧Tab (handled by the
  focused editor, fed by the registry) to the next / previous editor tab, wrapping around. They act only while the
  editor has focus (the menu items are disabled otherwise, so the keys reach the terminal); ⌃Tab is never a menu key
  equivalent. The shown editor gets focus.
- **Rationale:** Step 18 (editor tabs); ⌘1…⌘9 are out of scope.
- **Acceptance:** As stated; the four combinations are unique in the registry.
- **Source:** `App/Shortcuts/ShortcutRegistry.swift`, `App/Commands/EditorTabCommands.swift`, `EditorTabKeyCommands.swift`,
  `EditorTabSwitchRouter.swift`; `Packages/EditorKit/Sources/EditorKit/EditorKeyCommand.swift`.
- **Verification hint:** `ShortcutRegistryTests.swift::tabSwitchingShortcutsAreUnique`, `::appKitModifierFlagsMatchTheModifiers`;
  `EditorTabMenuTests.swift::controlTabIsNotAMenuKeyEquivalent`; `EditorTabsOpenTests.swift::nextAndPreviousWrapAround`,
  `::nextAndPreviousWithNoOrOneTab`; `EditorTabsFocusTests.swift::switchingTabsByKeyboardFocusesTheShownEditor`,
  `::editorKeyCommandsUseTheKeymapAndSwitchTabs`; `EditorRequestsTests.swift::keyCommandsRunForTheirKeysOnly`. The
  keys in a real window: not live-checked.

### FR-KEY-09 · Keymap presets
- **Statement:** Kite shall offer two keymap presets, JetBrains (macOS) (the default) and Kite classic, with exactly
  the keys of the KEY table. Kite classic shall keep every shortcut Kite had before presets. New AI Session
  (`newAISession`, step 40, next to New Terminal Tab) is ⇧⌘T in both presets. The preset is one typed
  setting (`AppSettings.keymapPreset`, default `.jetBrains`, defined once); one `KeymapSettingsViewModel` in
  `AppEnvironment` holds the current `Keymap`. F-keys and arrows are keys of their own (`NSF12FunctionKey`,
  `KeyEquivalent.upArrow`) and read "F12", "↑", "↓" in hints (EN + VI).
- **Rationale:** User scope 2026-11-02 (`docs/DECISIONS.md` "Resume: Phase 2 scope chosen by the user"); ADR 0030.
- **Acceptance:** As stated; both presets match the table literally; the default is J.
- **Source:** `App/Shortcuts/` (`ShortcutRegistry*.swift`, `Keymap.swift`, `KeymapPreset.swift`, `ShortcutBinding.swift`,
  `ShortcutContext.swift`), `App/Settings/AppSettings.swift`, `App/ViewModels/Settings/KeymapSettingsViewModel.swift`.
- **Verification hint:** `KeymapPresetTableTests.swift` (all); `KeymapConflictTests.swift::defaultPresetIsJetBrains`;
  `KeymapSettingsViewModelTests.swift::defaultsToJetBrains`, `::changingThePresetPersistsAndUpdatesTheKeymap`;
  `ShortcutDisplayTextTests.swift::jetBrainsKeysRead`.

### FR-KEY-10 · Settings → Keymap
- **Statement:** Settings shall have a Keymap tab with a preset picker and a read-only table of every action with its
  shortcut in the chosen preset ("None" when unbound) and the fixed system keys Kite does not own (⌘, Settings…;
  ⇧⇧ Search Everywhere from round C), marked "fixed". A search field filters by action name (in the app's language,
  case- and diacritic-insensitive) and by shortcut text. EN + VI; theme tokens; light and dark.
- **Rationale:** Brief 25 round A1 item 5.
- **Acceptance:** As stated.
- **Source:** `App/Views/Settings/KeymapSettingsView.swift`, `KeymapTableView.swift`, `KeymapRowView.swift`;
  `App/Models/Settings/KeymapTable.swift`, `KeymapRow.swift`; `App/Shortcuts/FixedShortcut.swift`.
- **Verification hint:** `KeymapSettingsViewModelTests.swift` (rows, search, names in both languages);
  renders `k-keymap-light.png`, `k-keymap-dark.png` (`SettingsSnapshotTests.swift::keymapTab`).

### FR-KEY-11 · Conflict rule
- **Statement:** Two bindings conflict when their shortcuts are equal and their contexts overlap; `global` overlaps
  every context, `editor` and `fileTree` overlap only themselves. No preset may have a conflict or bind a reserved
  system key (⌘Q ⌘H ⌥⌘H ⌘M ⌘C ⌘V ⌘X ⌘Z ⇧⌘Z ⌘A ⌘N ⌘, ⌘` ⇧⌘` ⌘⇥ ⇧⌘⇥, one list:
  `ShortcutRegistry.reservedSystemShortcuts`). In the real main menu no two items share a key equivalent in either
  preset. ⌘⌫ under J: Move to Trash is the one routed menu item (enabled only with tree focus, `TrashCommandRouter`);
  Delete Line is an editor key command (`EditorKeyCommand`, round A2), which the focused editor runs before the menu.
- **Rationale:** Brief 25 round A1 item 7.
- **Acceptance:** As stated; a planted duplicate is reported by `Keymap.conflicts()`.
- **Source:** `App/Shortcuts/Keymap.swift`, `ShortcutContext.swift`, `ShortcutRegistry.swift`.
- **Verification hint:** `KeymapConflictTests.swift` (all); `KeymapMenuLiveTests.swift::noTwoMenuItemsShareAKeyEquivalent`;
  `KeymapKeyDispatchTests.swift::commandDeleteMatchesOnlyMoveToTrash`.

### FR-KEY-12 · Menus and key handlers follow the preset live
- **Statement:** Every menu command, the hidden Bigger alias, the editor's and the tree's own key handlers and the
  shortcut hints shall read the current keymap; choosing a preset changes every window at once. An unbound action's
  menu item stays, without a key equivalent. After a change Kite asks every top-level menu to update
  (`MainMenuKeymapRefresher`): SwiftUI applies new commands to its menu items only then, and AppKit would otherwise
  still match the old keys. Shifted keys (⌃⇧=, ⇧F6, ⌥⇧↑, ⇧⌘O) match real key events (AppKit matches them through
  the keyboard layout). Menu keys typed with the terminal focused reach the menu, never the shell.
- **Rationale:** Brief 25 round A1 items 2, 4, 9.
- **Acceptance:** As stated.
- **Source:** `App/Commands/*Commands.swift`, `HiddenMenuAlias.swift`, `CodeFontBiggerAlias.swift`,
  `ChangesToolWindowAlias.swift`, `MainMenuKeymapRefresher.swift`,
  `EditorTabKeyCommands.swift`, `EditorLineKeyCommands.swift`, `EditorLineCommands.swift`; `App/Models/Files/FileTreeKeyAction.swift`; `App/Shortcuts/KeymapEnvironmentModifier.swift`.
- **Verification hint:** `KeymapMenuLiveTests.swift::switchingThePresetChangesTheRealMenuKeys`,
  `::keyPressUsesTheNewPresetAtOnce`; `MainMenuKeymapRefresherTests.swift` (both); `ViewMenuTests.swift` (all);
  `KeymapKeyDispatchTests.swift::everyShiftedMenuShortcutMatchesItsRealKeyEvent`,
  `::shiftedEditorKeyCommandsMatchTheirRealKeyEvents`, `::shiftF6IsTheTreeRenameKey`,
  `::menuKeysWithTerminalFocusRunTheMenuAndSendNoBytes`; `TerminalMenuKeyEquivalentTests.swift`,
  `TerminalZoomKeyEquivalentTests.swift`; `KeymapMenuLiveTests+EditorActions.swift` (⌘E and the round-A2 Edit items in
  both presets); `KeymapMenuLiveTests+ToolWindows.swift` (the tool window keys, ⌥F12 as a real menu item, round B).
  Not verified: a key delivered by AppKit to the terminal when no menu item takes it (the test host is never the
  active app); any key typed live.

### FR-KEY-13 · Tool window keys: show and focus, focus, hide
- **Statement:** View → Tool Windows shall list Files, Changes, Search and Terminal with the current preset's keys
  (J ⌘1 / ⌘0 (+ hidden ⌘9 alias) / ⌘3 / ⌥F12; C ⌘1 / ⌘2 / ⌘3 / ⌃`); Files, Changes and Terminal carry a check mark
  while shown; the items act on the key project window and are disabled otherwise. The key of a hidden tool window
  shows and focuses it (tree, Changes list, active terminal); of a shown but unfocused one only focuses it; of the
  focused one hides it and gives the keyboard to the focus fallback: the editor when it has a tab, else the terminal
  when shown, else the sidebar's shown tool window, never nobody (UX1-03, `ToolWindowsViewModel.focusFallback()`).
  While a branch switch or a stash runs, a tool window key (and Maximize Terminal, ⌘T, Open Terminal Here) is queued
  and performed when git ends, the last one asked winning; when git ends on a card that must be read (a refusal, an
  error, the stash question) the queued move is dropped (UX1-18). Search (⌘3) is a plain item without a check mark since round C2: like
  Find in Files (⇧⌘F) it opens the Find in Files popup with its query focused (FR-SEARCH-14). The keys are menu key
  equivalents, so the terminal never receives them.
- **Rationale:** Brief 25 round B items 2, 6, 7.
- **Acceptance:** As stated.
- **Source:** `App/Commands/ToolWindowCommands.swift`, `ChangesToolWindowAlias.swift`, `HiddenMenuAlias.swift`,
  `App/ViewModels/Window/ToolWindows/ToolWindowsViewModel.swift`; ADR 0033.
- **Verification hint:** `ToolWindowsViewModelTests.swift` (toggle cases); `ToolWindowsFocusTests.swift` (all);
  `ToolWindowsFocusFallbackTests.swift`, `ToolWindowsFocusFallbackWindowTests.swift` (all, UX1-03);
  `RunningGitKeepsItsCardTests.swift` (tool window keys and ⌘T queued, UX1-18), `FocusMoveQueueTests.swift` (all);
  `KeymapMenuLiveTests+ToolWindows.swift` (all: keys live in both presets, ⌥F12 / ⌃` through `NSApp.sendEvent` with a
  terminal first responder, 8 × ⌘9); `ChangesToolWindowAliasTests.swift` (all);
  `KeymapMenuLiveTests.swift::noTwoMenuItemsShareAKeyEquivalent`. Live keys: pending.

### FR-KEY-14 · Esc returns to the editor
- **Statement:** Esc in Files or Changes (tree, list) shall give the editor keyboard focus,
  unless an input method is composing text (Esc then cancels the composition). With no editor tab open Esc gives the
  keyboard to the terminal when it is shown, else to the sidebar's shown tool window (the focus fallback, UX1-03). In the Terminal Esc goes to the shell (vim, Claude Code); the terminal is left with its tool window key.
  Rename fields and sheets keep their own Esc. Esc in the Find in Files popup closes it and gives the keyboard back to
  the view that had it before (FR-SEARCH-14), which may be the terminal.
- **Rationale:** Brief 25 round B item 3 (IntelliJ's default); round C2.
- **Acceptance:** As stated.
- **Source:** `App/Views/Window/ToolWindows/ToolWindowFocusModifier.swift`, `App/Models/Shared/TextInputComposition.swift`.
- **Verification hint:** `ToolWindowsFocusTests.swift::escapeInTheTreeReturnsFocusToTheEditor`,
  `::changesKeyFocusesTheListAndEscapeReturnsToTheEditor`, `::findInFilesFocusesThePopupQueryAndEscapeRestoresThePreviousFocus`,
  `ToolWindowsFocusFallbackWindowTests.swift` (all, no editor tab); `ToolWindowsFocusFallbackTests.swift` (all);
  `TextInputCompositionTests.swift` (both); `ToolWindowsViewModelTests.swift::escapeFocusesTheEditorElseTheTerminal`. Esc during a real IME
  composition: pending (live).

---

### FR-KEY-15 · Reopen Closed Tab (⌥⇧⌘T)
- **Statement:** File > Reopen Closed Tab (right after Close Tab / Close Window), ⌥⇧⌘T in both keymaps, and an item in
  the context menu of the terminal panel's tabs, the editor's file tabs and the editor area's terminal tabs shall bring
  back the last tab closed in this project window, a file or a terminal, newest first; again goes further back. Each
  project keeps its own list, in memory only (gone when the project closes or Kite quits), at most
  `Limits.maxClosedTabs` (20) entries. Close Others / Close Tabs to the Right note each tab; a close the user cancelled
  notes nothing. A file comes back in the same pane if that pane still exists, at its place in the strip, with its
  caret, scroll, soft wrap and Markdown preview; a file open again already is selected; a file that is gone shows a
  banner and its entry is dropped; text the user chose not to save does not come back. A terminal comes back as a new
  shell in the same folder with the tab's name, in the panel or the editor area where it was, with its old output above
  it only while "Restore terminal output" is on (in memory, capped by the restore limits; FR-TERM-25 unchanged); it
  never runs a command again and never resumes an AI session. Diff and image tabs are not kept. Every item is disabled
  while the list is empty.
- **Rationale:** REOPENTAB brief (Supervisor, 2026-12-09); the standard browser and IDE command.
- **Acceptance:** As stated.
- **Source:** ADR `docs/decisions/2026-12/2026-12-11-reopen-closed-tab.md`; `ClosedTabHistory.swift`,
  `WorkspaceViewModel+ReopenClosedTab.swift`, `EditorTabsViewModel+Reopen.swift`, `TerminalTabsViewModel+Reopen.swift`,
  `CloseCommands.swift`, `ReopenClosedTabMenuItem.swift`.
- **Verification hint:** `ClosedTabHistoryTests.swift` (all), `EditorTabsReopenTests.swift` (all),
  `WorkspaceReopenClosedTabTests.swift` (all), `ReopenClosedTabShortcutTests.swift` (both),
  `ReopenClosedTabMenuTests.swift`, `EditorBufferViewStateTests.swift`; live rows `reopentab/*` (menu, ⌥⇧⌘T, context
  menus, Split and Tabs, split panes, second window, dark, VI).

---

## L10N — Localization

String tables (all in String Catalogs, source language `en`, with `en` and `vi` for every key, counted with a
script from the `.xcstrings` files):

| Table | File | Keys | Used for |
|---|---|---|---|
| `Localizable` (app) | `App/Resources/Localizable.xcstrings` | 21 | Menus, open panel, welcome, recents, project-open errors, banner dismiss, shortcut glyphs |
| `Workspace` | `App/Resources/Workspace.xcstrings` | 74 | Sidebar tabs, tree, file details, git panel, `FileInfoError`, context menu, name sheet, Trash dialog, `FileActionError` |
| `Terminal` | `App/Resources/Terminal.xcstrings` | 17 | Terminal panel, tabs, menus, exit texts, `TerminalPanelError`, fallback notice |
| `Localizable` (CoreKit) | `Packages/CoreKit/Sources/CoreKit/Resources/Localizable.xcstrings` | 3 | `ProcessError` |
| `GitErrors` | `Packages/CoreKit/Sources/CoreKit/Resources/GitErrors.xcstrings` | 4 | `GitError` |
| `TerminalErrors` | `Packages/CoreKit/Sources/CoreKit/Resources/TerminalErrors.xcstrings` | 3 | `TerminalError` |
| `FileSystemErrors` | `Packages/CoreKit/Sources/CoreKit/Resources/FileSystemErrors.xcstrings` | 12 | `FileSystemError` (11 cases), `FileInfoError` |

### FR-L10N-01 · English and Vietnamese
- **Statement:** Kite shall show every user-facing text from a String Catalog, through `String(localized:)` or
  `LocalizedStringKey`, in English and Vietnamese. Every key has both languages.
- **Rationale:** `CLAUDE.md §4`: "all user-facing text goes through a String Catalog … English + Vietnamese".
- **Acceptance:** (1) Each `vi` table has every `en` key. (2) The English values differ from their keys. (3) The
  host app ships the `vi` localization. (4) The error enums have VI text that differs from EN.
- **Source:** `CLAUDE.md §4`.
- **Verification hint:** `LocalizationTests.swift::vietnameseTableHasEveryEnglishKey`, `::englishErrorStringsDifferFromTheirKeys`;
  `WorkspaceLocalizationTests.swift::everyEnglishKeyExistsInVietnamese`, `::englishValuesDifferFromTheirKeys`;
  `TerminalLocalizationTests.swift::vietnameseTerminalTableHasEveryEnglishKey`; `BundleConfigurationTests.swift::hostAppShipsVietnameseLocalization`;
  `GitErrorLocalizationTests.swift::englishAndVietnameseDiffer`; `FileSystemErrorLocalizationTests.swift::hasEnglishAndVietnameseText`;
  `ProcessErrorTests.swift::vietnameseLocalizationExistsAndDiffersFromEnglish`; `TerminalErrorTests.swift::vietnameseTranslationExistsAndDiffersFromEnglish`.
  The Vietnamese UI was never checked visually (`docs/slp/reports/07a-app-shell.md`).

### FR-L10N-02 · Formatted messages and locale-aware values
- **Statement:** Kite shall keep the arguments of formatted messages (paths, counts, codes) in every language, and
  format file sizes and dates for the user's locale.
- **Rationale:** `CLAUDE.md §4`.
- **Acceptance:** (1) Formatted messages contain their argument in both languages. (2) `FileDetail` uses
  `.byteCount(style: .file)` and `Date.FormatStyle` with the locale.
- **Source:** `CLAUDE.md §4`; `App/Models/Files/FileDetail.swift`.
- **Verification hint:** `WorkspaceLocalizationTests.swift::formattedMessagesAreLocalized`;
  `TerminalLocalizationTests.swift::exitFormatsKeepTheirArgument`, `::panelErrorMessages`;
  `FileSystemErrorLocalizationTests.swift::codedErrorsIncludePathAndCode`. Counts in `sidebar.tab.changes.count` and
  `git.aheadBehind` are formatted with `String(format:)` (`%lld`), not with a locale-aware number format (see FR-GIT-07).

### FR-L10N-03 · Kit errors localized in their own module
- **Statement:** Kite's typed errors in CoreKit shall carry their own string tables (bundle `.module`), so they are
  localized wherever they are shown.
- **Rationale:** `docs/slp/STATE.md` design choice: "Kits with `LocalizedError` ship their own `Localizable.xcstrings`
  (EN + VI, `Bundle.module`)".
- **Acceptance:** `errorDescription` of `ProcessError`, `GitError`, `FileSystemError` and `TerminalError` reads its
  table from `.module`, and every case has text in both languages.
- **Source:** `docs/slp/STATE.md`; `Packages/CoreKit/Sources/CoreKit/*Error.swift`.
- **Verification hint:** `GitErrorLocalizationTests.swift::exactMessages`, `GitErrorServiceCaseTests.swift::gitNotFoundExactMessages`,
  `FileSystemErrorLocalizationTests.swift::errorDescriptionUsesCatalogKey`, `TerminalErrorTests.swift::descriptionIsNonEmptyWithoutPlaceholdersOrFullPaths`.

### FR-L10N-04 · No unused strings
- **Statement:** Kite's String Catalogs shall contain no keys that the code does not use.
- **Rationale:** DECISIONS 2026-10-29 "Step 7b" step 8 clean-ups: "remove the unused `workspace.sidebar.*` keys and
  `SymbolName.sidebar`".
- **Acceptance:** Every key in each `.xcstrings` file is referenced in `App/` or `Packages/*/Sources`. Today
  `workspace.sidebar.empty` and `workspace.sidebar.title` (`App/Resources/Localizable.xcstrings`) and
  `SymbolName.sidebar` are still present and unused (grep found no reference).
- **Source:** DECISIONS 2026-10-29 "Step 7b file tree + git panel accepted".
- **Verification hint:** grep of each key; similar guards exist: `LocalizationTests.swift::launchPlaceholderIsGone`,
  `TerminalLocalizationTests.swift::bottomPanelPlaceholderKeysAreGone`.

---

## ERR — Errors

### FR-ERR-01 · Typed errors, always visible
- **Statement:** Kite shall represent every failure as a case of a typed `enum …Error: Error, LocalizedError`, and
  show it to the user, either in the error banner or in place (git panel, terminal tab). Nothing is silently
  swallowed; `try?` is only used with a comment.
- **Rationale:** `CLAUDE.md §6`.
- **Acceptance:** (1) Every error enum below conforms to `LocalizedError`. (2) Each `catch` in `App/` either reports
  to the banner, shows the error in place, or is a documented silent case (restoring the last project, a vanished
  subfolder). (3) There is no `try?` in `App/` or `Packages/*/Sources` (grep).
- **Source:** `CLAUDE.md §6`.
- **Verification hint:** code review (grep `catch`, `try?`); the tests named per enum below.

### FR-ERR-02 · `ProcessError` (CoreKit)
Table `Localizable` (CoreKit). Shown through `GitError.processFailed` (banner) or used as a fallback reason (FR-ENV-03).

| Case | When | Message key (EN) |
|---|---|---|
| `launchFailed(executable:reason:)` | `Process.run()` threw | `Could not start “%@”: %@` |
| `timedOut(executable:timeout:)` | did not finish within the timeout; terminated | `“%@” did not finish within %@ and was stopped.` |
| `cancelled(executable:)` | the calling task was cancelled; terminated | `“%@” was cancelled and stopped.` |

- **Statement:** Kite shall report process failures with these cases and messages, naming only the executable's
  last path component.
- **Rationale:** `CLAUDE.md §6`. **Source:** `Packages/CoreKit/Sources/CoreKit/ProcessError.swift`.
- **Acceptance:** Each case has a non-empty EN and VI message that names the executable.
- **Verification hint:** `ProcessErrorTests.swift::descriptionIsNonEmptyAndNamesExecutable`, `::launchFailedIncludesReason`,
  `::vietnameseLocalizationExistsAndDiffersFromEnglish`; `FoundationProcessRunnerTests.swift::nonexistentExecutableThrowsLaunchFailed`.

### FR-ERR-03 · `GitError` (CoreKit)
Table `GitErrors`. `notARepository` is shown as the empty state (FR-GIT-08); the others go to the banner and give
the `unavailable` state (FR-GIT-09).

| Case | When | Message key |
|---|---|---|
| `notARepository` | exit 128 and stderr contains "not a git repository" | `git.error.notARepository` |
| `parseFailed(detail:)` | porcelain or rev-parse output cannot be parsed (detail never shown) | `git.error.parseFailed` |
| `commandFailed(exitCode:)` | any other non-zero exit; killed by signal N → `-N` | `git.error.commandFailed %lld` |
| `gitNotFound` | no `git` on the resolved PATH | `git.error.gitNotFound` |
| `processFailed(ProcessError)` | launch failure, timeout, cancellation | the wrapped `ProcessError` message |

- **Statement:** Kite shall classify git failures into these cases. It never puts stderr in an error.
- **Rationale:** `CLAUDE.md §6`; DECISIONS 2026-10-29 "Step 4" (`commandFailed` never carries stderr).
- **Source:** `Packages/CoreKit/Sources/CoreKit/GitError.swift`, `Packages/GitKit/Sources/GitKit/GitFailureClassifier.swift`.
- **Acceptance:** As in the table; `parseFailed`'s detail is not in the message.
- **Verification hint:** `GitErrorLocalizationTests.swift::exactMessages`, `::parseFailedDoesNotExposeDetail`;
  `GitErrorServiceCaseTests.swift::processFailedUsesWrappedMessage`; `GitServiceFailureTests.swift::probeFailureMapping`,
  `::statusNonZeroExitIsMapped`, `::runnerErrorsAreWrapped`, `::checkIgnoreFailuresAreMapped`.

### FR-ERR-04 · `FileSystemError` (CoreKit)
Table `FileSystemErrors`. Shown in the banner (FR-TREE-09, FR-TREE-10, FR-TREE-16 to FR-TREE-19, FR-TREE-25). The message
includes the full path (the name for `invalidName`). A write without permission maps to `permissionDenied`, whose
text says "read" (case kept unchanged; see `docs/slp/reports/14-tree-context-menu.md`).

| Case | When | Message key |
|---|---|---|
| `notFound(URL)` | path does not exist | `fileSystem.error.notFound %@` |
| `permissionDenied(URL)` | `EACCES` / `EPERM` / no read permission | `fileSystem.error.permissionDenied %@` |
| `notADirectory(URL)` | path is not a directory | `fileSystem.error.notADirectory %@` |
| `readFailed(URL, code:)` | any other Cocoa / POSIX error | `fileSystem.error.readFailed %@ %lld` |
| `watchFailed(URL)` | the FSEvents stream could not be created or started | `fileSystem.error.watchFailed %@` |
| `invalidName(String)` | a typed name fails `FileNameValidator` (FR-TREE-20); the message quotes the name | `fileSystem.error.invalidName %@` |
| `nameTaken(URL)` | create or rename onto an existing item (`EEXIST`, `NSFileWriteFileExistsError`) | `fileSystem.error.nameTaken %@` |
| `outsideProject(URL)` | the item's folder is outside the project root (FR-TREE-19) | `fileSystem.error.outsideProject %@` |
| `projectRootNotModifiable(URL)` | rename or trash of the project root itself | `fileSystem.error.projectRootNotModifiable %@` |
| `writeFailed(URL, code:)` | any other create / rename error | `fileSystem.error.writeFailed %@ %lld` |
| `trashFailed(URL, code:)` | any other Move to Trash error | `fileSystem.error.trashFailed %@ %lld` |
| `copyFailed(URL, code:)` | copying a dropped item failed for another reason (FR-TREE-25) | `fileSystem.error.copyFailed %@ %lld` |
| `copyIntoItself(URL)` | a folder was dropped on itself or a folder inside it (FR-TREE-25) | `fileSystem.error.copyIntoItself %@` |
| `alreadyInFolder(URL)` | the dropped item is already in the target folder (FR-TREE-25) | `fileSystem.error.alreadyInFolder %@` |
| `replacesSource(URL)` | the item to replace holds the one being copied (FR-TREE-25) | `fileSystem.error.replacesSource %@` |

- **Statement:** Kite shall map listing, watching and file operation failures to these cases.
- **Rationale:** `CLAUDE.md §6`. **Source:** `Packages/CoreKit/Sources/CoreKit/FileSystemError.swift`, `Packages/FileSystemKit/Sources/FileSystemKit/FileSystemErrorMapping.swift`.
- **Acceptance:** Each case uses its catalog key and has EN + VI text.
- **Verification hint:** `FileSystemErrorLocalizationTests.swift::errorDescriptionUsesCatalogKey`, `::hasEnglishAndVietnameseText`,
  `::formatDiffersFromItsKeyInBothLanguages`, `::codedErrorsIncludePathAndCode`, `::invalidNameQuotesTheNameNotAPath`;
  `FileManagerDirectoryListerTests.swift::permissionDenied`; `FileManagerFileOperatorTests.swift::createFileOverAnExistingFileIsNameTakenAndKeepsItsContent`;
  `FileOperatorContainmentTests.swift::trashFailureIsTrashFailedWithItsCode`.

### FR-ERR-05 · `TerminalError` (CoreKit)
Table `TerminalErrors`. Shown in the failing terminal tab (FR-TERM-13, FR-TERM-14).

| Case | When | Message key (EN) |
|---|---|---|
| `noUsableShell` | `ShellEnvironment.shell == nil` | `No usable shell was found. Check the login shell set for your user account.` |
| `workingDirectoryMissing(URL)` | the project folder is missing or not a folder | `The folder “%@” does not exist or is not a folder.` |
| `startFailed(shell:)` | the backend could not spawn the shell | `Could not start the shell “%@”.` |

- **Statement:** Kite shall report terminal start failures with these cases. Messages show only the last path
  component, never a full path.
- **Rationale:** `CLAUDE.md §6`. **Source:** `Packages/CoreKit/Sources/CoreKit/TerminalError.swift`.
- **Acceptance:** As in the table; no full paths, no unfilled placeholders.
- **Verification hint:** `TerminalErrorTests.swift::descriptionIsNonEmptyWithoutPlaceholdersOrFullPaths`,
  `::workingDirectoryMissingNamesOnlyTheFolder`, `::startFailedNamesOnlyTheShell`.

### FR-ERR-06 · `ProjectOpenError` (App)
Table `Localizable` (app). Shown in the banner (FR-PRJ-09). The path has `~` for the home folder.

| Case | When | Message key |
|---|---|---|
| `notFound(path:)` | nothing exists at the chosen or recent path | `error.project.notFound` |
| `notADirectory(path:)` | the path is not a directory | `error.project.notADirectory` |
| `file(FileOpenError)` | a single file could not be opened (FR-PRJ-11) and no project window shows it | `error.file.notFound`, `error.file.notAFile`, `error.file.unreadable`, `error.file.needsProject` |

- **Statement:** Kite shall report project-open failures with these cases.
- **Rationale:** `CLAUDE.md §6`. **Source:** `App/Models/Projects/ProjectOpenError.swift`.
- **Acceptance:** As in the table.
- **Verification hint:** `LocalizationTests.swift::projectOpenErrorDescriptionIsLocalized`;
  `ProjectPickerViewModelTests.swift::openingMissingPathShowsNotFoundAndKeepsRecents`, `::openingRegularFileShowsNotADirectory`.

### FR-ERR-07 · `FileInfoError` (App)
Table `Workspace`. Shown in the banner (FR-TREE-06).

| Case | When | Message key |
|---|---|---|
| `unreadable(path:)` | the selected item's attributes cannot be read | `fileInfo.error.unreadable` |

- **Statement:** Kite shall report a failure to read the selected item's details with this case.
- **Rationale:** `CLAUDE.md §6`. **Source:** `App/Models/FileInfoError.swift`.
- **Acceptance:** As in the table.
- **Verification hint:** `FileManagerFileInfoProviderTests.swift::missingFileIsUnreadable`;
  `WorkspaceViewModelTests.swift::unreadableSelectionGoesToTheBanner`.

### FR-ERR-08 · `TerminalPanelError` (App)
Table `Terminal`. Shown in the failing tab.

| Case | When | Message |
|---|---|---|
| `start(TerminalError)` | the session could not start, including no usable shell | the wrapped `TerminalError` message |
| `unsupportedView` | `session.view` is not an `NSView` | `terminal.error.unsupportedView` |

- **Statement:** Kite shall show why a tab has no running shell with these cases.
- **Rationale:** DECISIONS 2026-10-29 "Step 6" (typed error when the cast fails). **Source:** `App/Models/TerminalPanelError.swift`.
- **Acceptance:** As in the table.
- **Verification hint:** `TerminalLocalizationTests.swift::panelErrorMessages`; `TerminalTabsLifecycleTests.swift::unsupportedViewIsATypedError`.

### FR-ERR-09 · Internal failures that are not shown as errors
- **Statement:** Kite shall turn the internal failures of environment capture into a fallback reason, not a
  user-facing error:
  - `EnvironmentOutputParser.Failure` (`markerMissing`, `noEntries`) becomes
    `ShellEnvironmentFallbackReason.markerMissing` or `.unparsableOutput`;
  - `ShellEnvironmentFallbackReason` (`noUsableShell`, `processFailed`, `unsuccessfulExit`, `markerMissing`,
    `unparsableOutput`) is surfaced as the fallback notice (FR-ENV-04).
- **Rationale:** The environment capture never fails; it falls back (`ShellEnvironmentProvider.resolve()` doc).
- **Acceptance:** As stated.
- **Source:** `Packages/ProcessKit/Sources/ProcessKit/EnvironmentOutputParser.swift`,
  `LoginShellEnvironmentProvider.swift`, `Packages/CoreKit/Sources/CoreKit/ShellEnvironmentFallbackReason.swift`.
- **Verification hint:** `EnvironmentOutputParserTests.swift::missingMarkerThrows`, `::markerWithNothingAfterThrowsNoEntries`;
  `LoginShellEnvironmentProviderTests.swift::missingMarkerFallsBack`, `::markerWithoutEntriesFallsBackAsUnparsable`.

### FR-ERR-10 · Error banner
- **Statement:** Kite shall show one error banner at the top of the window. A project-open error takes precedence
  over the workspace's error. The workspace has a single error slot that the tree, git panel, file details and
  watcher report to; the latest message wins. The banner stays until dismissed.
- **Rationale:** `CLAUDE.md §6`: errors surface to the UI with a readable message.
- **Acceptance:** (1) Reporting sets the message, and the newest replaces the older one. (2) Dismiss clears it. (3)
  With both errors present, the project-open error is shown.
- **Source:** `CLAUDE.md §6`; `App/ViewModels/Window/Workspace/WorkspaceErrorReporter.swift`, `App/Views/Window/Launch/RootView.swift`.
- **Verification hint:** `ProjectPickerViewModelTests.swift::dismissErrorClearsIt`;
  `GitPanelViewModelTests.swift::otherErrorGoesToBannerAndKeepsLastStatus`. Precedence: code review of
  `App/Views/Window/Launch/RootView.swift`; no test found.

### FR-ERR-11 · `FileActionError` (App)
Table `Workspace`. Shown in the banner (FR-TREE-22).

| Case | When | Message key |
|---|---|---|
| `openFailed(path:)` | Open with Default App: `NSWorkspace.open` returned `false` | `fileAction.error.openFailed %@` |

- **Statement:** Kite shall report a failed Open with Default App with this case.
- **Rationale:** `CLAUDE.md §6`. **Source:** `App/Models/Files/FileActionError.swift`.
- **Acceptance:** The banner shows the message with the path.
- **Verification hint:** `FileTreeActionsAdapterTests.swift::openFailureShowsTheBanner`;
  `WorkspaceLocalizationTests.swift::everyEnglishKeyExistsInVietnamese`.
