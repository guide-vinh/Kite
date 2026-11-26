# Step 34 merged: trash alert crash was a test teardown path
- **Date:** 2026-11-07
- **Author:** Not recorded.

- **Decision:** `FileTreeTrashKeyTests` answers the trash dialog by pressing the alert's own buttons through
  `AppTests/Support/AlertSheetProbe.swift`, which also counts sheet ends done from inside a SwiftUI render pass. Test-only.
- **Reason:** answering through the view model while the alert is up makes SwiftUI order the sheet out during layout;
  the close animation then crashes the test host (SIGSEGV in the update cycle). Users always press the buttons, which
  closes the sheet from the button action. Repro: 10 of 10 runs failed before, 10 of 10 passed after.
  Report `docs/slp/reports/34-trash-alert-crash.md`.
- **Open:** other dialogs (terminate terminal, unsaved changes) not checked for the same test path; the test host keeps
  about 513 windows alive.
- **Supervisor clean gate on main `9550bce`:** exit 0. App 2082, TerminalKit 732, TerminalCore 572, GitKit 305, EditorKit 216,
  FileSystemKit 160, CoreKit 93, ProcessKit 74. 0 restarts.
