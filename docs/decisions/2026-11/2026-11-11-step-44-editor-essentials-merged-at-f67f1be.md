# Step 44: editor essentials, merged at `8564bbd`
- **Date:** 2026-11-11
- **Author:** Not recorded.

- **PO request, 2026-11-11:** plan what an IDE needs and build it part by part (roadmap `docs/slp/ROADMAP-ide.md`, brief `docs/slp/briefs/44-editor-essentials.md`).
- **Built:** bracket matching and auto-close, soft wrap, show whitespace, multiple cursors and select next occurrence, indentation/bracket folding, trim trailing whitespace and final newline on save, Markdown preview, image preview.
- **Settings:** editor options live in a new Settings > Editor tab; "Use preview tab" moved there from General (General keeps the file tree, projects and the AI session).
- **Save clean-up:** off by default, and never trims trailing whitespace in Markdown files (two trailing spaces are a line break).
- **Markdown preview:** ⇧⌘V in both presets (VS Code's key; Kite has no Paste and Match Style). It loads only images inside the project, after resolving symlinks, and opens external links only after a confirmation: no network, no reading outside the project.
- **Carets:** with several carets, auto-close is skipped and line actions act on the primary caret. Select Next Occurrence is ⌃G in JetBrains and ⌥⌘E in Kite classic (⌘D is Duplicate Line).
- **Folding:** the fold marker column is always reserved (+13 pt gutter, so no width jump on hover); open markers show on hover; folds are per tab and not persisted. Keys: JetBrains ⌘-/⌘=/⇧⌘-/⇧⌘=, classic ⌥⌘←/→ and ⌥⇧⌘←/→.
- **Known limit (Supervisor):** image tabs and preview images do not reload when the file changes on disk.
- **Render check (Supervisor, main):** run 1 complete, 2045 files, 0 restarts. Run 2 had 2 test-timeout restarts (`TerminalPolishSnapshotTests.terminalPanel`, `GitCommitSnapshotTests.area`) while another Lead built outside the lock, so it is missing 275 files. Of the files compared, 1702 are identical and 8 differ: all 8 are `p-tabs-overflow-*`, a step 42 timing defect where the strip is sometimes not yet scrolled to the selected pill. That defect goes to step 43. Against `reference-r42-run1`, the Lead's run had 1640 identical files, 82 new and 263 differing, all on the expected list or explained (17 Search Everywhere renders list the new Markdown Preview command).
- **Not run:** the real app (8 live-check steps are in the report), VoiceOver speech.
- **Supervisor clean gate on main `8564bbd`:** exit 0. App 2494, TerminalKit 800, TerminalCore 572, EditorKit 435, GitKit 305, FileSystemKit 170, CoreKit 110, ProcessKit 95. 0 restarts. Evidence `build/evidence/44/` (ignored); render reference is now `build/evidence/44/reference-r44-run1`. Report `docs/slp/reports/44-editor-essentials.md`.
