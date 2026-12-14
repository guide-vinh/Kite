# 05 — UI states (as built, Phase 1)

Spec version 1.0 (Phase 1), 2026-10-29. Every state below is derived from the view models and views in `App/`
(state enums and view conditionals); the file/type named for each state is where the behaviour lives. Quoted text is
the English value from the string catalogs (`App/Resources/Localizable.xcstrings`, `Workspace.xcstrings`,
`Terminal.xcstrings`, `Settings.xcstrings`, `Themes.xcstrings`); every key also has a Vietnamese value.

> **Layout-agnostic.** This file describes *behaviour* — what is shown, when, which actions are available and what
> each action leads to — not pixels, colours or positions. A visual redesign is in progress in pen.app
> (`design/kite-ui.pen`; its review will be `docs/slp/reviews/design-ui.md` when it lands). A redesign may move or
> restyle anything here, but must keep these states and transitions unless the spec is changed.

## 1. Window and top-level states

The Welcome window (`Window` scene, id `welcome`, root `RootView`) and project windows (`WindowGroup` with a
`ProjectWindowID` value, root `ProjectWindowView`; `App/KiteApp.swift`). A project window holds one or more projects
(its rail tiles) and shows its active one; a project is never in two windows (FR-PRJ-08, FR-PRJ-10; until step 42c
each project had its own window). The window title is the active project's folder name ("<file> — <project>" while a
file is open). Minimum window size: `Layout.windowMinWidth` × `Layout.windowMinHeight`.

```mermaid
stateDiagram-v2
    state "Launching - restore open projects" as Launching
    state "Welcome window" as Welcome
    state "One or more project windows" as ProjectWindows
    [*] --> Launching
    Launching --> ProjectWindows : projects.windows (or projects.open) has folders that still exist - one window per record, Welcome dismissed
    Launching --> Welcome : nothing to restore, all missing, or running under tests
    Welcome --> ProjectWindows : open succeeds - project window opens, Welcome dismissed
    Welcome --> Welcome : open fails - error banner
    ProjectWindows --> ProjectWindows : another project opened - joins the current window as its active project (Open projects in - New window - a new window), or the window holding it comes forward
    ProjectWindows --> ProjectWindows : open fails - error banner in the window the command came from
    ProjectWindows --> ProjectWindows : a project window closes - only its projects' workspaces close
    ProjectWindows --> Welcome : the last project window closes
```

| Trigger | Behaviour | Source |
|---|---|---|
| Launch | The Welcome window's `RootView` task and any window the system restores await the same `ProjectWindowsModel.restoreIfNeeded()` (single flight), which takes `ProjectPickerViewModel.windowsToRestore()` once: the stored `projects.windows` records (each window's projects and its active one; when the key was never written, `projects.open` and the legacy `projects.lastOpened` are migrated into one window, `ProjectWindowRecord.migrated`), keeping only folders that are still directories and in no earlier window (missing ones skipped **with no error**; a window left without projects is dropped; the active one is kept if it still exists). One project window opens per record and Welcome is dismissed if any opened (since step 42c; before, one window per project from `projects.open`). Disabled under tests (`KITE_UNDER_TEST=1`). The Welcome screen re-checks the recents' availability. | `ProjectPickerViewModel.windowsToRestore`, `ProjectWindowsModel+Restore`, `RootView` |
| File > Open Folder… (⌘O) or welcome button | Non-modal folder panel (prompt "Open", message "Choose a project folder"). Cancel changes nothing. | `openFolderFromPicker`, `OpenPanelFolderPicker` |
| A folder is chosen / a recent is clicked | Validated off the main thread. Success: the folder moves to the top of recents (max `Limits.maxRecentProjects` = 10) and goes where Settings → General → "Open projects in" says (`ProjectWindowRouter.place`): by default it joins the current window as its active project, with New window it gets a window; a project already open becomes the active project of its window, which comes forward. Other projects are untouched. The window gets its workspace from `WorkspaceRegistry`, which appends it to `projects.open`. Failure: the error is shown in the project window the command came from, or in the Welcome banner, and nothing else changes. | `open(_:reportingTo:)`, `didOpen(_:)`, `ProjectWindowPresenter`, `WorkspaceRegistry.workspace(for:)` |
| A project window closes | On `NSWindow.willCloseNotification` the workspaces of its projects close (pane sizes saved, only their terminal shells and file watching ended) and are removed from `projects.open`. If no project window remains, the Welcome window reopens. | `ProjectWindowObserverView` → `WorkspaceRegistry.close(_:)`, `showsWelcome` |
| App quits | Every workspace saves pane sizes and ends its shells; `projects.windows` (and `projects.open`) are kept so relaunch reopens those windows with their projects and active one. | `ProjectWindowView` (`willTerminateNotification`) → `WorkspaceRegistry.prepareForTermination()` |

## 2. Error banner

A single dismissible banner over the top of the window content (`RootView`, `ErrorBannerView`): an error icon, the
localized message (selectable text) and a "Dismiss" button.

| Rule | Detail |
|---|---|
| Sources | (1) Project open failures (`ProjectPickerViewModel.error`). (2) The open workspace's error slot (`WorkspaceErrorReporter`): tree listing, `.gitignore` check, git status, file details, file watcher. |
| Priority | A project-open error is shown in preference to a workspace error; only one banner is visible. |
| Replacement | Each slot holds one message; the latest report replaces the previous one. |
| Clearing | "Dismiss" clears that slot. A successful project open clears the open error. |
| Messages (open errors) | "The folder “%@” could not be found." · "“%@” is not a folder." (path abbreviated with `~`). |
| Not an error | Restore-on-launch failure; a loaded subfolder that disappears; the folder not being a git repository. |

## 3. Welcome screen

`WelcomeView`, `RecentProjectsListView`. Shown when no project is open.

| Element | Behaviour |
|---|---|
| Header | App icon, "Welcome to <app name>", "Open a folder to start working." |
| "Open Folder…" button | Same as ⌘O. |
| "Recent Projects" | Section heading, always shown. |

| State | Shown | Actions |
|---|---|---|
| **No recents** | "No recent projects". | Open Folder…. In File > Open Recent, "Clear Recent Projects" is disabled. |
| **With recents** | A scrolling list (max height `Layout.recentsMaxHeight`), most recent first. Each row: folder name, abbreviated path, folder icon. | Click opens the project. Context menu "Remove from Recent Projects" removes it (persisted). |
| **Recent folder missing** | Row stays in the list, dimmed (`Layout.unavailableOpacity`), with a "missing folder" icon and the caption "Folder not found". | Row is disabled (cannot be opened); can still be removed. In File > Open Recent the same item is disabled. |

Availability is re-checked when the welcome screen appears and whenever the recents list changes; until the first
check completes, every recent is treated as available. File > Open Recent lists the same items by name, then
"Clear Recent Projects" (empties the list, persisted).

## 4. Workspace

`WorkspaceView` → `WorkspaceSplitView` (nested `NSSplitView`s): **sidebar** on the left; on the right, the **main
area** above the **bottom panel** (terminal). On appearance the workspace starts once
(`WorkspaceViewModel.start()`): it starts the file watcher, lists the project root, and connects git when the shell
environment is ready — concurrently.

| Behaviour | Detail | Source |
|---|---|---|
| Pane sizes | Sidebar width and bottom panel height come from settings (`layout.sidebarWidth`, `layout.bottomPanelHeight`); the sidebar is clamped to its `Layout` min/max, the bottom panel only to its minimum and to what leaves the main area its minimum height (no panel maximum, step 42 B); dragging updates them and writes them after `Timing.layoutSaveDebounce` idle, or immediately when the workspace's views disappear (the project leaves its window, the window closing) / the app quits. A project switch in the window keeps both projects' views and their pane sizes (UX1-01). The main area keeps `Layout.mainAreaMinWidth` / `mainAreaMinHeight` and absorbs window resizes. | `WorkspaceLayoutViewModel`, `WorkspaceSplitCoordinator` |
| App becomes active | The git panel refreshes. | `WorkspaceViewModel.applicationDidBecomeActive` |
| Watcher could not start | Banner with the watcher error; the tree works without live updates. | `WorkspaceViewModel.startWatching` |

### 4.1 Sidebar

`SidebarView`: a segmented control "Files" / "Changes" switches between the file tree and the git panel. The Changes
label shows "Changes (N)" when the git panel shows N > 0 changed files (distinct paths), else "Changes". The
selected segment starts at Files for each workspace and is not persisted.

### 4.2 File tree ("Files")

`FileTreeView`, `FileTreeOptionsBar`, `FileTreeRowView`, `FileTreeViewModel`.

| State | Condition | Shown |
|---|---|---|
| **Not yet listed** | Root listing has not completed (`isRootLoaded == false`). | Options row and an empty list. There is no spinner or "loading" text. |
| **Empty folder** | Root listed and no visible rows. | "This folder is empty." |
| **Rows** | Root listed with entries. | Flat list of visible rows: indent per depth, a disclosure chevron for expandable folders, an icon (symlink, package, folder or file) and the name. Order comes from the lister: folders first, then Finder-like name order. The name's tooltip shows only while the name is truncated (UX1-15). A row takes the click that brings the window back from another app (UX1-12). |
| **Listing error** | A listing fails. | Banner with the `FileSystemError` message. For the root, the tree keeps whatever it showed before (an empty list if the root was never listed — not the empty-folder text). For a subfolder, its loaded children and expansion are dropped (it shows collapsed). A loaded subfolder that no longer exists (`notFound`) is dropped silently, no banner. |
| **Ignore check error** | `.gitignore` filtering fails for a folder. | Banner; that folder is shown unfiltered. |

| Action | Effect |
|---|---|
| Click a chevron | Expands (lists the folder the first time only) or collapses. Collapsing keeps the children, so re-expanding does not list again. Symlinks and packages (e.g. `.app`) never expand. |
| Select a row | Main area shows that item's details (§4.4). |
| Right-click | File context menu (§4.2.1). |
| View Options menu → "Show Hidden Files" | Persisted (`fileTree.showHiddenFiles`, default off); every loaded folder is listed again, expansion kept. |
| View Options menu → "Respect .gitignore" | Persisted (`fileTree.respectGitignore`, default on); every loaded folder is listed again. **Disabled** until a repository root is known (not a repository / git unavailable → disabled, no filtering). |
| File system change | Only loaded folders named by the event are listed again (all loaded folders when a rescan is required). Removed subfolders drop their state. Newer listings of a folder always win over older ones. |

#### 4.2.1 Context menu, name sheet, Move to Trash (step 14)

`FileContextMenu` (model), `FileContextMenuContent`, `FileTreeActionsViewModel`, `FileActionsPresenter`,
`FileNameSheet`. Requirements FR-TREE-13 to FR-TREE-23.

| Right-click on | Enabled | Disabled (shown) | New File/Folder create in | Terminal opens in |
|---|---|---|---|---|
| Folder row | all | — | the folder | the folder |
| File, package or symlink row | all | — | its parent | its parent |
| Empty area (also the "This folder is empty." state) — the project root | New File…, New Folder…, Reveal in Finder, Open Terminal Here, Paste, Copy Path | Open with Default App, Copy, Duplicate, Copy Relative Path, Rename…, Move to Trash | the root | the root |

Menu order, dividers between groups: New File…, New Folder… · Reveal in Finder, Open with Default App, Open
Terminal Here · Copy (⌘C), Paste (⌘V), Duplicate (⌘D) · Copy Path, Copy Relative Path · Rename… · Move to Trash (⌘⌫
hint, destructive style). Open Terminal Here is also disabled while no terminal tab can be opened (environment
loading); Paste (pasted into the "New File/Folder create in" folder) while the clipboard holds no files (TREEMENU).

| State | Shown |
|---|---|
| **Name sheet** | Sheet over the window: title "New File" / "New Folder" / "Rename “name”", the folder ("In “folder”"), a focused name field (Rename: prefilled; on macOS 15+ the name without its extension is selected, on macOS 14 the whole name), the validation message once the name was edited or confirmed while invalid, Cancel (Esc) and Create / Rename (Return; disabled while the name is invalid). A service error closes the sheet and shows the banner. |
| **Move to Trash dialog** | "Move “name” to the Trash?" — "You can restore it from the Trash in Finder." — destructive "Move to Trash", "Cancel". Nothing is trashed until the destructive button is chosen. |
| **After create / rename** | The parent folder is listed at once, its ancestors expanded, and the new item selected. |
| **After Move to Trash** | The parent is listed again; a selection equal to or inside the trashed item is cleared. |

| Key (tree list focused) | Effect |
|---|---|
| Return | Rename… of the selected row (handled by the list only, never a menu key equivalent). |
| ⌘⌫ | File > Move to Trash: the confirmation dialog for the selected row. Disabled without tree focus, without a selection, or while a terminal has focus. |

### 4.3 Git panel ("Changes")

`GitPanelView`, `GitPanelHeaderView`, `GitChangeRowView`, `GitPanelViewModel`, state enum `GitPanelState`
(`App/Models/Git/Changes/GitPanelState.swift`). The panel is **read-only**: no stage, discard, commit or refresh actions exist.
Each change row has a read-only context menu (FR-TREE-15): Reveal in Finder, Open with Default App, Open Terminal
Here (the file's folder), Copy Path, Copy Relative Path; Reveal/Open/Terminal are disabled for a deleted file, Copy
Relative Path for a file outside the project folder.
Header text is selectable.

```mermaid
stateDiagram-v2
    state "Waiting for environment" as Waiting
    state "Loading" as Loading
    state "Ready - last good status" as Ready
    state "Not a repository" as NotRepo
    state "Unavailable" as Unavailable
    [*] --> Waiting
    Waiting --> Loading : shell environment ready, git services attached
    Loading --> Ready : status read
    Loading --> NotRepo : notARepository
    Loading --> Unavailable : any other GitError - banner
    Ready --> Ready : refresh succeeds, or fails - banner, last status kept
    Ready --> NotRepo : notARepository
    NotRepo --> Ready : status read
    NotRepo --> Unavailable : any other GitError - banner
    Unavailable --> Ready : status read
    Unavailable --> NotRepo : notARepository
```

| State | Shown |
|---|---|
| **Waiting for environment** / **Loading** | Small spinner and "Reading git status…" (both look the same). |
| **Not a repository** | Empty state "Not a git repository" — "This folder is not inside a git repository, so there are no changes to show." No banner. |
| **Unavailable** | Empty state "Git status unavailable" — "Git status could not be read. The error is shown above." The banner carries the `GitError` message (e.g. git not found, timeout, non-zero exit, parse failure). |
| **Ready — header** | Branch line plus, when present, ahead/behind and an operation notice (see below). |
| **Ready — clean** | Header, then empty state "No changes" — "The working tree matches the last commit." |
| **Ready — changes** | Header, then sections in this order, empty ones omitted: "Conflicted", "Staged", "Changes" (unstaged), "Untracked". Each row: repository-relative path (renames/copies as "original → path", truncated at the head, full path in the tooltip only while the name or folder is cut or dropped, UX1-15; the hover and its row actions follow the pointer when rows move under it, UX1-08) and a status label ("Modified", "Added", "Deleted", "Renamed", "Copied", "Type changed", "Conflicted", "Untracked", …). A file both staged and modified appears in both sections. |

Header variants (`GitStatusPresentation`):

| Repository state | Branch line | Extra |
|---|---|---|
| On a branch | Branch name | With an upstream, only the non-zero counts: "↑1 ↓2", "↑1" or "↓2"; none in sync (both zero) or without an upstream. |
| Detached HEAD | "Detached at <first 7 hex digits>" (`Limits.shortObjectIDLength`) | — |
| Unborn branch (no commits yet) | "<branch> — No commits yet" | — |
| No branch headers reported | "Unknown branch" | — |
| Merge in progress | (as above) | Notice "Merge in progress". |
| Rebase in progress | (as above) | Notice "Rebase in progress". |

Refresh triggers: git attached (first read), every file system event in the project, the app becoming active.
Refreshes are coalesced: one in flight, at most one follow-up. When a refresh reports a different repository root
(or none), the tree's `.gitignore` context is updated.

### 4.3a Run ("Run", step 47)

`RunPanelView` (`RunTasksSection`, `RunTaskRowView`, `RunProblemsSection`, `RunProblemRowView`, `RunNoteRow`),
`RunPanelViewModel`. The third navigator chip (after Files and Changes), View > Tool Windows > Run, ⌘4 in both
presets (FR-RUN-05, FR-RUN-09). One list: Tasks above, Problems of the latest started run below.

| State | Tasks section | Problems section |
|---|---|---|
| **Loading** (first detection) | "Tasks" header, refresh disabled; spinner row "Finding tasks…". | "Run a task to see its problems here." |
| **Tasks** | Header with the task count and refresh; groups "Make", "Scripts", "Swift" (empty ones omitted), each row: group glyph, name, description or command line (cut at its end), Run button on hover and on the focused selection; the command line is the help. | As above until a run starts. |
| **Empty** | "No tasks found in Makefile, package.json or Package.swift." | As above. |
| **Manifest failed** | One row per failed manifest: red warning glyph and the readable message (e.g. "“package.json” is not valid JSON…"); the other manifests' groups still show. | As above. |
| **Running** | (unchanged) | Header with Run Again; summary "build — Running…". |
| **Ended** | (unchanged) | Summary "build — Succeeded" / "Failed (exit 2)" / "Ended without a result", then "Errors: N, warnings: M" and "N more not shown" when the parser's cap was hit; then the problem rows (severity glyph, `file:line:col`, message on one line; full message and project-relative path in the help), or "No problems found in the output.". A row whose file does not resolve inside the project is dimmed and its help says why; it opens nothing. |
| **No shell integration** | (unchanged) | Note "Automatic problems need shell integration (zsh)…" with the Read Output link; after it, "Reading the output…", then the rows; the state reads "Read from the output". |

Detection triggers: the segment's first appearance, the refresh button, a file event that changed a manifest
(debounced by `Timing.runManifestDebounce`). Return runs the selected task or opens the selected problem; a double
click on a task runs it, a click on a problem opens it.

### 4.4 Main area

`WorkspaceMainView`, `EditorPaneView`, `EditorViewModel`, `FileDetailViewModel` (state enum `FileDetailContent`).

| State | Condition | Shown |
|---|---|---|
| **Project summary** | Nothing selected (`.none`). | Project folder name and full path (selectable). |
| **Editor** | A text file is selected (tree or Changes row) and loaded. | Directly under the editor tab strip (§4.5; no header row: the name and unsaved dot are in the tab, the Info button → Get Info card under it at the strip's trailing end, a non-activating panel that never takes the
keyboard, UX1-11), the editor: line-number gutter, highlighted text in the app theme's colours, current-line band. Window title "<file> — <project>". |
| **Editor, unsaved changes** | The buffer differs from the saved text. | The dot in the file's tab (§4.5); the close button's edited dot. File > Save (⌘S) enabled. |
| **Editor, read-only** | Over 2 MiB (also no highlighting) or not writable. | Slim notice bar (lock glyph) with the reason under the tab strip, above the changed-on-disk bar; text selectable, not editable; Save disabled. |
| **Editor, changed on disk** | Another program changed the file while it has unsaved changes. | Calm notice bar "This file changed on disk." with Reload and Keep Mine above the editor. (While clean, the file reloads silently.) |
| **Editor, deleted on disk** | The open file no longer exists. | Slim notice bar "deleted on disk" under the tab strip; the text stays; Save disabled. Cleared when the file reappears. |
| **Editor, find** | ⌘F with the editor focused. | The system find bar above the text. |
| **Unsaved-changes dialog** | Closing a dirty tab, Move to Trash of a dirty tab's file (or a folder above it), window close or quit while a tab is dirty. Selecting another file never asks. | One file: sheet "Do you want to save the changes you made to “<file>”?" — Save / Don't Save / Cancel. Several files (Close Others / to the Right, trash of a folder, window close, quit): one sheet "…to N files?" listing them — Save All / Don't Save / Cancel. |
| **Binary / too large** | Binary file, or over 20 MiB. | Notice bar ("Binary file — not shown in the editor" / too large with the limit) over Get Info. |
| **Not found** | The selected file does not exist (e.g. a deleted Changes row). | The notice only (no error banner). |
| **Folder details** | A folder is selected. | Folder icon, name, full path, "Kind: Folder", "Modified" when available. |
| **Load / details error** | Reading the file or its attributes fails. | Error banner; the main area returns to the project summary. |

A newer selection always wins: a slow read for an older selection is discarded.

### 4.5 Editor tab strip

`EditorTabBarView`, `EditorTabButton`, `EditorInfoButton`, `EditorTabContextMenuContent`, `EditorTabsViewModel` (step 18,
ADR 0026; step 21). The strip is the main column's top row, level with the traffic lights and the sidebar's title row
(height = the window's title-bar row, `TitlebarGeometry.rowHeight`; its bottom hairline inside the row); the editor
starts directly under it. Styled like the terminal strip (`tabStripBackground`, separator hairline, accent line under
the active tab; same tab paddings and widths) in every theme, light and dark. Empty space right of the tabs acts as
the title bar: drag moves the window, double-click runs the system's title-bar action (zoom by default). The Info
button sits at the trailing end while the active tab shows a text file.

| State | Condition | Shown |
|---|---|---|
| **Hidden** | No editor tabs. | The top row is an empty window-drag row (title-bar height, same drag / double-click behaviour); the main area as in 4.4 (summary, folder details) starts directly under it. |
| **Tabs, one active** | At least one tab and an active tab. | Strip in the top row above the main area; the active tab has primary text, an × and the accent line; its file is shown below. Window title "<file> — <project>". |
| **Tabs, none active** | A folder is selected while tabs are open. | Strip stays; the main area shows the folder's Get Info (or the summary); no tab highlighted; title is the project name. |
| **Preview tab** | Only with Settings › General › "Use preview tab" on (off by default: every single click opens a permanent tab): the tab opened by a single click and not pinned. | Title in italics. Accessibility label "<name>, preview". |
| **Dirty tab** | The tab's buffer has unsaved changes. | A dot in the trailing slot instead of the ×; hovering shows the ×. Accessibility label "<name>, edited". |
| **Hovered tab** | Pointer over an inactive tab. | × in the trailing slot; tooltip with the project-relative path (absolute outside the project) when it differs from the name or the name is truncated (UX1-15). While the pointer is over the strip the tabs keep their widths; after a close the next tab takes the slot and shows its × under the pointer (UX1-08). |
| **Overflow** | The tabs do not fit at their minimum width. | The strip scrolls horizontally; the active tab is scrolled into view. |
| **Tab context menu** | Right click on a tab. | Close; Close Others (2+ tabs); Close Tabs to the Right (not the last tab); Keep Open (preview only); divider; Reveal in File Tree, Reveal in Finder, Copy Path, Copy Relative Path (Reveal in File Tree and Copy Relative Path disabled outside the project). |
| **Deleted on disk** | The tab's file (or a folder above it) was trashed or removed. | The tab stays; notice bar "deleted on disk" under the strip, text kept, Save disabled. |

Interactions: click activates and focuses the editor; double click pins; middle click closes; ⌘W closes the active
tab while the editor has focus; ⇧⌘] / ⇧⌘[ (Window menu) and ⌃Tab / ⌃⇧Tab switch tabs while the editor has focus.

## 5. Terminal (bottom panel)

`TerminalPanelView`, `TerminalTabBarView`, `TerminalTabButton`, `TerminalTabContentView`, `TerminalHostView`,
`TerminalTabsViewModel`, `TerminalTab`. One panel per workspace.

### 5.1 Panel states

```mermaid
stateDiagram-v2
    state "Environment loading" as EnvLoading
    state "Tabs" as Tabs
    state "No tabs" as NoTabs
    [*] --> EnvLoading
    EnvLoading --> Tabs : environment ready - first tab opens once
    Tabs --> NoTabs : last tab closed
    NoTabs --> Tabs : New Tab button or Cmd-T
    Tabs --> Tabs : new tab, close tab, select tab
```

| State | Condition | Shown | Actions |
|---|---|---|---|
| **Environment loading** | `ShellEnvironmentLoader.state == .loading` | Spinner and "Loading your shell environment…". | ⌘T disabled. |
| **Tabs** | Environment ready, ≥ 1 tab | Tab bar (each tab: title + close button; "New Tab" + button right after the last tab, tooltip "New Tab (⌘T)"; the branch accessory at the trailing edge; when the tabs no longer fit at their minimum width they scroll and "+" stays pinned just before the branch accessory; selected tab highlighted; an inactive pill shows a faint outline and a short title is not padded to the overflow minimum, UX2-02; while the pointer is in the header the pills keep their widths, so title changes and closes move nothing under it, UX1-07, UX1-08; a pill's tooltip only when its title is truncated or the full session title says more, UX1-15) over the selected tab's content. All tabs stay alive; switching never recreates a session. | Click a tab to select; close button closes it; + / ⌘T opens a tab at the end and selects it. |
| **No tabs** | Environment ready, every tab closed | Empty state "No Terminal Tabs" — "Open a new tab to start your shell in this project." and a "New Tab" button. | "New Tab" / ⌘T. |
| **Fallback notice** (overlay row, any state) | The environment's source is `.fallback` and the notice was not dismissed in this workspace | Info icon and "Your login shell environment could not be loaded, so the terminal uses the app's environment. Some tools may be missing from PATH." with a dismiss button. Non-blocking: tabs still work. | Dismiss (per workspace; it shows again in the next opened project). |

Closing a tab ends its shell; if it was selected, the tab now at the same position (or the new last tab) is selected.

### 5.2 Tab states

```mermaid
stateDiagram-v2
    state "Running" as Running
    state "Exited" as Exited
    state "Start error" as StartError
    [*] --> Running : session started
    [*] --> StartError : no usable shell, unsupported view, or start throws
    Running --> Exited : shell ends - code, signal or unknown
    Exited --> Running : Restart
    StartError --> Running : Try Again succeeds
    StartError --> StartError : Try Again fails
    Running --> [*] : tab closed - shell terminated
    Exited --> [*] : tab closed
    StartError --> [*] : tab closed
```

| State | Shown | Actions |
|---|---|---|
| **Running** | The live terminal (login shell in the project root, resolved environment, font from settings `terminal.fontName` / `terminal.fontSize`; system monospaced font when no name is set). The tab title follows the shell's window title (OSC 0/2), initially the shell's name. When the tab becomes visible, keyboard focus moves into the terminal; not a terminal shown in the editor pane without the keyboard (SPLIT), and not over the file or diff tab that had the keyboard at quit when terminals come back as tabs after a relaunch (PANERESTORE); in Split layout, at a relaunch, the panel's terminal takes it only when it had it at quit, when no editor tab had it, or when the record does not say (written by an older build): an editor tab (file, diff or editor-area terminal) that had it at quit gets it back (SPLITKEY). Resizing the panel resizes the terminal. | Typing; Edit > Copy / Paste / Select All through the responder chain; ⌘W closes the tab while the terminal has focus. |
| **Exited** | The terminal output stays; a bar below it reads "Process exited with code N." / "Process was terminated by signal N." / "Process ended with an unknown status." with a "Restart" button. | Restart starts a new shell in the same tab (same position); close. |
| **Start error** | Instead of a terminal: "Terminal Unavailable", the error message (selectable) and "Try Again". Title falls back to "Terminal". | Try Again (same as Restart); close. |

Start error messages (`TerminalError` via `TerminalPanelError`):

| Cause | Message |
|---|---|
| No usable login shell (`ShellEnvironment.shell == nil`) | "No usable shell was found. Check the login shell set for your user account." Try Again fails the same way until the account's shell is fixed. |
| Project folder missing | "The folder “<name>” does not exist or is not a folder." |
| Shell could not be spawned | "Could not start the shell “<name>”." |
| Session view not an `NSView` | "The terminal view could not be displayed." |

### 5.3 Terminal menu commands

`App/Commands/TerminalCommands.swift`, `CloseCommandRouter`, shortcuts from `ShortcutRegistry`.

| Item | Enabled when | Effect |
|---|---|---|
| File > New Terminal Tab (⌘T) | A workspace is focused and its environment is ready. | Opens and selects a new tab. |
| File > New AI Session (⇧⌘T) | Same as New Terminal Tab (`canCreateTab`, `canStartAISession`). A running tool check does not disable it (UX1-10): the sparkle button stays enabled and says "Checking for “<tool>”…" meanwhile. | Opens and selects a new tab in the project root at once, then checks the tool alongside (the login-shell probe's answer is cached per environment). The AI command from Settings → General (empty = `claude`) is held until the answer and typed at the shell's first prompt (at once if the prompt came already). If the tool is not found, nothing is typed, the tab stays a plain shell and a dismissible notice names the tool. |
| File > Close Tab / Close (⌘W) — one item | Label "Close Tab" while a terminal view has keyboard focus and a tab exists; otherwise "Close". Disabled when there is no key or main window (its disabled state may not refresh live; the route is re-checked at click time). | Close Tab ends the selected tab's shell; Close closes the window. |

Closing the window (not the app) keeps the workspace and its shells alive until another project opens or the app
quits (DECISIONS.md 2026-10-29, "Step 7c terminal UI accepted").

> **Open point (code reading, not verified live):** `WorkspaceViewModel.start()` is one-shot (`didStart`). If the
> window is closed and reopened, the new `WorkspaceView`'s `.task` returns at once, and the file watcher that ended
> with the old view's task is not restarted, so the tree would no longer update live (git still refreshes when the
> app becomes active). Raised as hypothetical in `docs/slp/reviews/07b-tree-git.md` finding 3; the 7c window-close
> behaviour makes it reachable.

## 6. Settings window

`SettingsView` (SwiftUI `Settings` scene, ⌘,). Three toolbar tabs; the window opens on General. Every control
applies at once; there is no OK / Apply and no error state (settings writes cannot fail visibly: the store logs).
The window is drawn in the app theme and follows the app-wide appearance.

| Tab | Shown | Actions | Leads to |
|---|---|---|---|
| **General** | "File tree": "Show hidden files", "Respect .gitignore", note "Used by windows opened from now on. Changing View Options in a window also updates these defaults." "Editor": "Use preview tab" (off by default) with a note on what it does. Values re-read from the store each time the tab appears. | Toggle any. | Tree defaults: stored; windows opened later start with them; open windows keep their own toggles. "Use preview tab": every window's next single click follows it (no reopen). |
| **Appearance** | "Appearance": System / Light / Dark (segmented). "Theme": six preview cards (3 × 2), each a miniature window in that theme for the current appearance and the theme name; the selected card has an accent ring and a check mark. | Pick an appearance; click a card, or focus cards with Tab, move with the arrow keys (no wrap) and pick with Space / Return. | Every window, the Settings window and every terminal (while "Match app theme") redraw in the theme / appearance at once. |
| **Terminal** | "Theme": "Match app theme" or a theme. "Font": "System monospaced" or an installed monospaced family (a stored family that is no longer installed stays listed). "Size": the value ("12.5 pt") and a stepper (8–36, step 0.5). "Preview": sample shell output in the chosen font and the effective terminal theme. | Pick a theme or font; step the size. | Every open terminal of every window takes the theme / font at once; new tabs start with it; the preview redraws. |

Accessibility: a card reads "<theme name>, theme" with the button trait and, when chosen, the selected trait; the
stepper reads "Size" and its value; the preview reads "Terminal preview with sample output".

## 7. Strings defined but not shown

`workspace.sidebar.title`, `workspace.sidebar.empty` (Localizable) and the view `EmptyPaneView` have no call site in
`App/` (scheduled for removal in Step 8, DECISIONS.md 2026-10-29, "Step 7b file tree + git panel accepted").
