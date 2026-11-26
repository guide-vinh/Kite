# Batch merge: T9A, T2B, T4+T6, T5, backlog fixes (step 29), rail extras (28b)
- **Date:** 2026-11-05
- **Author:** Not recorded.

- Supervisor clean gate on merged main `b49ef5a`: exit 0 — CoreKit 84, ProcessKit 72, GitKit 150, FileSystemKit 160, TerminalKit 202, TerminalCore 209, EditorKit 135, App 981.
- **Accepted Lead decisions:** T9A Ctrl wins over a composing Option; T5 recording format `.termrec` (line text) under `TerminalKitTests/Fixtures/sessions` (spec said `.ktrec` JSON); T4/T6 screen rules listed in their reviews (pending wrap, soft hyphen width 0, scrollback only from the normal screen with region at row 1, RIS clears / DECSTR keeps scrollback); F10b keeps raw path bytes, file URL from invalid bytes not possible on SDK 27 (index-only rows keep Open/Reveal disabled); rail expanded raises the window minimum to 800 pt.
- **Open:** worst-case scrollback 45.5 MiB > 40 MiB target (measure in T17, Release); low screen-fuzz counts (raise in T18); `git ls-files`/`git grep` parsers still strict UTF-8; htop/fzf recordings skipped (not installed).
