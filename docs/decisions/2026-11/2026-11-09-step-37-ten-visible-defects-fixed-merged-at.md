# Step 37: ten visible defects fixed, merged at `d220f05`
- **Date:** 2026-11-09
- **Author:** Not recorded.

- **User decisions:** item 2, hide the empty-editor content while the discard or amend card is open. Item 4, editor tab minimum 130 pt with tail truncation. Item 9, Settings height 794 at Extra Large only.
- **Supervisor decisions:** item 3, keep the scroller flash and add a 24 pt fade on rows cut at the trailing edge. Item 8, one-line hook title through a 3 pt title-to-× gap, because `.allowsTightening` changed nothing.
- **Lead decisions:** the fade applies to unified and split columns; the same badge fix on the project switcher (item 10b).
- **Open, reported to the user:** at Medium, editor tabs of `Sample1.swift` and `Sample8.swift` both read `Sample…`, so the digit that tells them apart is cut. A whole name needs about 150 pt. Kept at the user's 130.
- **Render check:** two full runs, 0 of 1751 files differ, 0 partly drawn frames. Against the step 30 reference 423 differ: 345 on the pre-made list, 30 new files, 48 off the list and explained: 16 `min-*discard*` (item 2 surface the list missed) and 32 branch popup files (one date cell; the fixture is dated from `Date()`; fixed-date work is in brief 39).
- **Not run:** the flash and fade during a real scroll, and the empty-state fade back, in the running app. Hook card at Small and Large: width probe only. Settings Terminal pane with a larger terminal font brings the cut back (0 pt spare at the default font).
- **Supervisor clean gate on main `d220f05`:** exit 0. App 2168, TerminalKit 732, TerminalCore 572, GitKit 305, EditorKit 222, FileSystemKit 164, CoreKit 93, ProcessKit 74. 0 restarts. Evidence `build/evidence/37/` (ignored); render reference for the next step is `build/evidence/37/reference-r37-run1`.
