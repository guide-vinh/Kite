# Step 35 merged: dialog test audit, no change needed
- **Date:** 2026-11-07
- **Author:** Not recorded.

- **Finding:** apart from the two `FileTreeTrashKeyTests` cases fixed in step 34, no test answers a dialog through its view
  model while the dialog is up. Full-suite sheet census: 3 began, 3 ended, 0 from a render pass. A scratch probe could
  trigger the hazard only through the model, never with the buttons or the ⌘Q replace path, so no user path was found.
  Report only (`docs/slp/reports/35-dialog-test-closes.md`); no code changed, so no Supervisor gate was run.
- **Open:** the test host keeps about 752 closed windows alive (test windows, 163 private `SPRoundedWindow` and find-bar
  overlays); holder not traced. 463 "NSHostingView is being laid out reentrantly" log lines in one full run.
