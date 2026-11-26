# Review C fixes (`docs/slp/reports/UX1-review-C.md`, report `UX1-fixes.md` §8)
- **Date:** 2026-11-16
- **Author:** Not recorded.

- **Mark resolved reads conflicted files (CLAUDE.md §6).** To count the remaining markers, Mark resolved reads only a
  file that git lists as conflicted, only after an explicit click, and only after the unsaved-edits question. It never
  logs the contents. A conflicted `.env` is therefore read for the count, as the user asked to resolve that very file.
  No skip list.
- **Window teardown (C-m8).** The app's window teardown is not changed before the release. The as-shipped release of
  a closed window's root view stays a known issue in `ProjectWindowReleaseTests`; the controller-drop runs are
  diagnostics, named as such.
- **Card focus after a switch (C-M1).** Every card that `hasOpenCard` counts gets the keyboard back when its project
  is shown again. Find in Files' query field does it on unhide, like `FocusOnAppearTextField`.
