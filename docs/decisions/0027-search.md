# 0027 — Search: Quick Open index, git grep vs folder walk, ⌘P over Print, overlay card, sidebar segment
- **Status:** Accepted (pending Supervisor review of step 19)
- **Date:** 2026-10-30
- **Note:** brief 19 named this file `0026-search.md`; 0026 is already the editor-tabs ADR (step 18), so it is 0027.

## Context
- The user added search to the scope (`../DECISIONS.md`, 2026-10-30 "Scope added by the user: search"): Quick Open
  (⌘P, files and folders by fuzzy name) and Find in Files (⇧⌘F, text across the project), results opening in the
  editor at the right line and column.
- CLAUDE.md §3 (protocols in CoreKit, one composition root), §5 (git CLI, machine-readable output only), §7 (launch
  < 1 s, 50k files), and the keystroke budget (< 50 ms on 50k files, also in Debug — brief 19 fix round A1).

## Decision
- **Index source.** `FileIndexing` (CoreKit) is implemented by `ProjectFileIndex` (FileSystemKit, an actor). Inside
  a repository with the tree's .gitignore toggle on, the entries come from one `git ls-files -z -t --cached --deleted
  --others --exclude-standard` (`GitLsFilesEnumerator`, GitKit); otherwise from a FileManager walk
  (`FileManagerProjectEnumerator`). The index honours the tree's hidden / .gitignore toggles ("what you can see in the
  tree is what you can open"); `.git` is always excluded.
- **Index lifecycle (App).** `ProjectIndexController` owns the workspace's one index, built by
  `SearchServices.makeFileIndex` (wired in `AppEnvironment`). It is installed after the tree's first listing and once
  git is known (the `ls-files` enumerator is handed over when git is available), rebuilt in a `.utility` task, rebuilt
  when a tree toggle changes, and every `FileChangeEvent` is forwarded (`apply`). Work is queued in request order off
  the main actor; failures go to the window's error banner. Quick Open shows "Indexing…" until the first build.
- **Find in Files searcher.** `git grep` (`GitGrepContentSearcher`) when the git panel reports a repository root, the
  FileManager walk (`FileManagerContentSearcher`) otherwise. `includeIgnored = !respectGitignore`, `includeHidden =
  showHiddenFiles`. Results are capped (`Limits.findInFilesResultLimit`, "Showing first N results"); files that hit
  the searcher's per-file cap are reported (`ContentSearchResult.cappedFiles`, "First N matches in this file").
- **Regex flavours.** POSIX ERE (`git grep -E`) in a repository, ICU (`NSRegularExpression`) in a plain folder. The
  highlight ranges always come from ICU (`LineMatchLocator`); when ICU finds nothing (an ERE-only construct), git's
  `--column` anchors the highlight. Case folding and word characters of `git grep -i/-w` are ASCII-only under
  `LC_ALL=C`.
- **⌘P replaces Print.** SwiftUI's File menu has Page Setup… / Print… (⌘P) in `.printItem`. Kite prints nothing, so
  `SearchCommands` replaces that group with Open Quickly… — exactly one ⌘P item (`SearchMenuTests`). Menu key
  equivalents are offered to the main menu before the focused view's `keyDown`; SwiftTerm / `KiteTerminalView` do
  not claim ⌘P or ⇧⌘F in `performKeyEquivalent` (`TerminalMenuKeyEquivalentTests`), so neither reaches the shell.
- **Quick Open is a SwiftUI overlay card** at the top centre of the project window (Xcode's Open Quickly), not an
  `NSPanel`: simpler focus handling, renderable offscreen. The field is an `NSTextField` whose delegate maps
  `moveUp:`/`moveDown:`/`insertNewline:`/`cancelOperation:` to the card. File results open like a tree click
  (`select(_:)`), folder results are revealed and selected in the tree on the Files tab.
- **Find in Files is the sidebar's third segment** ("Search", a fixed-width magnifying glass). Files and Changes are
  now sized in proportion to their labels (`.fillProportionally`) so "Changes (n)" fits at the narrowest sidebar.
- **Positions.** Searchers report UTF-16 columns and ranges; `open(url:line:column:length:)` takes characters.
  `CharacterColumn` converts them (bounds inside a character round outwards).

## Alternatives considered
- Always walking the folder for the index: slower on 50k files and would list ignored build output in a repository.
- `NSPanel` for Quick Open: real floating window, but separate key-window handling and not renderable in hosted tests.
- A debounce for Quick Open: not needed — a typed keystroke costs ≤ 22 ms in Debug on 50k entries (report 19 A1).
- Keeping Print… on another shortcut: Kite has nothing to print.

## Consequences
- One more segment in the sidebar; Files / Changes are no longer exactly equal width.
- The index costs memory proportional to the project (~51k entries in the perf fixture) and a re-enumeration per
  changed folder (a full rebuild when FSEvents reports the root).
- Not live-checked: ⌘P / ⇧⌘F typed with real terminal or editor focus, the overlay's click-outside hit testing over
  the AppKit split view, VoiceOver.
