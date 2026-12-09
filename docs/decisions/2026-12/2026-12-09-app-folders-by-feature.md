# App/ is grouped by feature inside each layer
- **Date:** 2026-12-09
- **Author:** Supervisor (brief REGROUP, asked for by the PO); folder list and record by the Peer

- **Context:** 30 `AppEnvironment*.swift` files lay in `App/`, and 491, 259, 197 and 126 Swift files directly in
  `App/Models`, `App/Views`, `App/ViewModels` and `App/Services`. Nothing could be found by looking.
- **Decision:** `App/Composition/` holds `AppEnvironment.swift` and its extensions. `KiteApp.swift` and
  `KiteAppDelegate.swift` stay in `App/`. The four layers of CLAUDE.md keep their place; inside each, files lie in
  feature folders with the same names in every layer. Files were only moved, none was edited.

  | Feature | What belongs there | Subfolders, where a layer has many files |
  |---|---|---|
  | Chat | the chat view of a session | Composer, Images, Rows |
  | Coordinator | the coordinator hub: folder, files, start, introduction | Dashboard, Handoff |
  | Editor | documents, notices, go to line | Preview (Markdown, images), Tabs (tabs and panes) |
  | Files | the file tree, file actions, drops, file details | Icons, Opening (files that come from outside) |
  | Git | everything read from or done to a repository | Branches, Changes, Commit, Diff, Trust, Worktrees |
  | LiveCheck | the Debug-only hook of the live checks (Services only) | |
  | MenuBar | the menu bar icon, its panel, account usage | |
  | Projects | the project model, icons, picker | Rail, Switcher |
  | Run | run tasks and their problems | |
  | Search | search fields and results, double Shift, Quick Open | FindInFiles, SearchEverywhere |
  | Sessions | AI sessions: agents, baseline, session changes, the board | |
  | Settings | the Settings window, whatever feature a setting is for | Controls |
  | Shared | pieces that several features use and none owns | Buttons, Notices, Popup |
  | Terminal | the terminal panel and its sessions | Attention, CommandHistory, ImageViewer, TabStrip, Tabs |
  | Updates | update check, feed, relaunch | |
  | Window | project windows, workspace, focus, quitting | Chrome, Launch (Welcome, Terms), ToolWindows, Workspace |

  Where a new file goes:
  1. Its layer, then the feature its name starts with. A view of the Settings window goes to Settings.
  2. `X+Y.swift` lies beside `X.swift`. An extension of a type the app does not declare (`EnvironmentValues+Chat.swift`)
     goes to the feature it is for.
  3. Shared only when two features use it and neither owns it; Shared stays under 10 % of the files.
  4. A folder holds at most 40 Swift files. Before that, group it in subfolders, with the names above where they fit.
  5. No folder for one or two files: they lie one level up. A feature with so few files in a layer joins its neighbour
     there: in ViewModels, MenuBar is in Sessions; in Views, Updates is in Window.

  `make test-app-sources` (`AppFolders` in `scripts/check-app-sources.py`) fails on a Swift file directly in a layer
  folder, on more than 40 Swift files in one folder of a layer, and on an `AppEnvironment*.swift` outside
  `App/Composition/`. The limit does not cover `App/Composition/`: one type and its extensions stay together.
- **Alternatives considered:** Feature folders at the top with the layers inside them: CLAUDE.md §2 and §3 and the
  source checks name the layers. One package per feature: needs access changes in nearly every file.
- **Consequences:** Open branches that add files to the old places fail the check after a merge until the files are
  moved. `git log --follow` shows the history of a moved file. Paths in older ADRs are the old ones.
