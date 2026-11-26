# Run and problems placement and run flow (S47; Supervisor decisions on the Lead's plan)
- **Date:** 2026-11-20
- **Author:** S47; Supervisor decisions on the Lead's plan

- **No new package.** Task detection (pure Makefile, `package.json` and `Package.swift` parsers, file reads only) lives
  in FileSystemKit, the pure compiler-output problem parser in ProcessKit, models and protocols in CoreKit. Reason:
  CLAUDE.md §2 fixes the kit list; both fit existing kits' roles.
- **Without active shell integration the Problems list offers "Read Output"**, which parses the run tab's scrollback
  on request. Reason: automatic problems need the command-end mark (zsh integration only); a manual path keeps other
  shells usable.
- **Run Again reuses the run tab while its shell is idle**, else opens a new tab. Reason: no tab pile-up per rerun.
- **PO-approved: a third sidebar segment "Run"** (Tasks above, Problems for the last run below). It is on View > Tool
  Windows > Run, ⌘4 in both presets. This changes the approved two-chip Floating Glass navigator. Reason: one
  persistent place for tasks and the problems of the last run, next to Files and Changes. The full render matrix
  runs once at the end of S47 because shared chrome changes.
