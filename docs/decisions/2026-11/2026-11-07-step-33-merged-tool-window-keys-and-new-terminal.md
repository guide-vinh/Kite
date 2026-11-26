# Step 33 merged: tool-window keys and new terminal tabs close an open card
- **Date:** 2026-11-07
- **Author:** Not recorded.

- **Decision:** a tool-window key (`toggleToolWindow`), ⌘T, Open Terminal Here and the terminal "+" close an open popup
  card before they take the keyboard (`WorkspaceViewModel+CardYield.swift`). A running git card still keeps itself open.
- **Reason:** found by step 30 in a hosted test: the Terminal toggle took the keyboard while the card stayed open.
- **Test fix:** `CommitOutputFadeTests.aLongOutputFadesUntilItsEnd` failed 3 of 6 full runs. The fade reports a height
  before the commit area settles; the test now waits (bounded) for the same scroller lookup, then requires it as before.
  Assertions unchanged. Peer: 10/10 suite runs, 3/3 `make test` green. Report `docs/slp/reports/33-terminal-toggle-popup.md`.
- **Open:** one full run crashed in SwiftUI closing the trash alert in `FileTreeTrashKeyTests` (log
  `build/evidence/33/test-app-crash33.log`); not caused by this step, to be its own step.
- **Supervisor clean gate on main `4b1672b`:** exit 0. App 2082, TerminalKit 732, TerminalCore 572, GitKit 305, EditorKit 216,
  FileSystemKit 160, CoreKit 93, ProcessKit 74. 0 restarts.
