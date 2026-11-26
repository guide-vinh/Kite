# Step 29 design accepted; user answers to Fable's questions
- **Date:** 2026-11-06
- **Author:** Not recorded.

- **Design:** Fable's git management spec, tokens and mockups are committed in `docs/design/git/` (commit d3c80e8).
  - 13 new diff and commit tokens across all 6 themes; 456 contrast pairs, 0 failures.
  - Branch shortcut: ⌃⇧`.
  - `git.pen` is not saved yet. The user must press ⌘S in Pen on `docs/design/git/git.pen`; the tool cannot save it.
- **User answers:**
  1. Clicking a staged file shows the index diff: what will be committed, compared with HEAD.
  2. No "Undo" on the commit toast. Commit stays strictly non-destructive; Amend, which asks for confirmation, is the way to fix a commit.
  3. Hunk navigation is ⌥↓ / ⌥↑ in both keymap presets.
- **Stage hunk:** marked "later" in the spec, so it is out of step 29 unless 29A shows it is simple and safe.
