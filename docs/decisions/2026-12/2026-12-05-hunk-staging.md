# Stage, unstage and discard one hunk with `git apply` of a one-hunk patch
- **Date:** 2026-12-05
- **Author:** HUNKS Peer (PLAN-021 track 4), under the Supervisor's PO full authority (2026-11-24); the header layout
  is a proposal until the PO picks one from the renders.

- **Context:** PLAN-021 track 4 and ADE-roadmap step 46 keep hunk stage / discard (confirmed) because reviewing an
  agent's diff is where it pays. CLAUDE.md §5: git CLI through `ProcessRunner`, machine-readable output only,
  destructive actions only from an explicit user action with a confirmation, typed errors. The diff tab already holds
  the parsed hunks (`GitFileDiff`, `GitDiffHunk`), but their text is lossy UTF-8 for display (`GitDiffLine.text`).
- **Decision:**
  - CoreKit: `GitHunkApplying` (`stageHunk`, `unstageHunk`, `discardHunkDestructively`), `GitHunkSelection` (the
    `GitDiffRequest`, the `GitFileDiff` and the `GitDiffHunk` the user saw), `GitHunkUnsupportedReason`, and three
    `GitError` cases: `.hunkStale`, `.hunkConflicted`, `.hunkUnsupported(reason)`, with EN/VI messages.
  - GitKit: `HunkPatchBuilder` (pure) writes a one-hunk patch: `new file mode` / `deleted file mode` headers for added
    and deleted files, a rename or copy as a change of the NEW path (so unstaging a hunk keeps the staged rename), no
    mode lines (a hunk moves content, never the mode), `\r` and `\ No newline at end of file` restored, paths C-quoted
    (`PatchPathQuoting`). The side `git apply` matches keeps its start line; the other is recomputed as if this were
    the only hunk, as `git add -p` does.
  - `CLIGitHunkService`: side check (stage: unstaged or untracked; unstage: staged; discard: unstaged), the patch,
    `git ls-files --stage -z -- <path>` (conflict stages → `.hunkConflicted`, gitlink → `.hunkUnsupported(.submodule)`),
    then `git apply --check` and `git apply` with the patch on stdin: `--cached` (stage), `--cached -R` (unstage), `-R`
    (discard, worktree only), always `--whitespace=nowarn --no-ignore-whitespace`. GitKit's default
    `-c core.fsmonitor=false -c core.hooksPath=/dev/null` stays on (apply runs no hook; the option makes sure).
    Exit 1 of either run → `.hunkStale`; anything else through `GitFailureClassifier`.
  - Refused before git runs: binary, type change, and any line whose text holds U+FFFD (the lossy decode cannot give the
    file's bytes back). The whole-file actions stay available for those.
  - UI (proposal, wiring after the PO's choice): **option A, labelled chips at the trailing end of every hunk header**
    ("Discard Hunk…" and "Stage Hunk" on the unstaged side, "Unstage Hunk" on the staged side; in split style only on
    the right column). The render `hunks-header-a-trailing-chips-split-dark-vi` shows the chips over the end of a long
    heading in a half-width column: when the chips do not fit after the heading, they drop their titles and keep the
    glyph, tooltip and VoiceOver label, as `DiffChipButton` already does in a narrow header. Discard asks first with the discard card (`QuickOpenCard`, Cancel default, ↩/esc cancel) showing
    the hunk's changed lines. A stale hunk reloads the diff and shows `.hunkStale` in the tab; no dialog. Keyboard:
    ⌥↓/⌥↑ already move between hunks; new `ShortcutRegistry` actions stage/unstage and discard the focused hunk, also
    in the Git menu. VoiceOver: each header an element with custom actions. Changes panel: no new control; a row
    click opens the diff tab whose hunks carry the actions (render `hunks-changes-entry`); a context menu item
    "Review Hunks…" is the fallback if the PO wants one.
- **Alternatives considered:**
  - Build the patch from the raw `git diff` bytes (keep bytes in the parser): exact for non-UTF-8 lines, but changes the
    shared parser and model for a rare case; refused lines can still use the file actions. Revisit if users hit it.
  - Re-run `git diff` and match the hunk before applying: `git apply --check` already proves the context still matches,
    in one process, and allows the same shifted-place apply as `git add -p`.
  - `git add -p` / `git reset -p` driven through stdin: interactive, human-readable prompts (§5 forbids parsing them).
  - Option B (icon buttons only on the hovered / focused hunk): least noise, but hover-only reveal is a known friction
    source (hidden until the pointer finds it) and icon meaning needs the tooltip.
  - Option C (text links after the `@@` text): close to the hunk's range, but its position moves with the heading's
    length, and in a narrow window the links fall off the visible part of a long heading.
- **Consequences:**
  - Hunk staging works for new, deleted, renamed, CRLF, no-final-newline and unicode-path files; temp-repo tests in
    `CLIGitHunkServiceTests` / `CLIGitHunkServiceRefusalTests`, pure ones in `HunkPatchBuilderTests` and
    `IndexEntryKindTests`.
  - Intent-to-add files (`git add -N`): Stage Hunk works (tested); Discard Hunk is refused with
    `.hunkUnsupported(.newFile)`, because `git apply -R` of their one "new file" hunk deletes the file, while the file's
    own Discard moves it to the Trash. A rebase stopped on a conflict behaves as a merge: clean paths stage, the
    conflicted path is refused (`CLIGitHunkServiceStateTests`). Lines that are not valid UTF-8 are refused.
  - Wired (PO chose option A, 2026-12-05): `DiffViewHandle.hunkAccessories` (EditorKit) shows `HunkHeaderChips` on
    the hunk rows on screen; `DiffHunkHeaderLayout` (pure, tested) drops the chip titles when they would cover the
    `@@` text and cuts that text with an ellipsis at the chips. ⌥S stages or unstages and ⌥⌫ discards the current
    hunk (`ShortcutAction.stageHunk` / `.discardHunk`, diff focus only). The Changes row's context menu has Review
    Hunks…. Each action refreshes the Changes list and the diff tabs; a failure (a stale hunk included) shows in the
    error banner. Scenario matrix:
    `docs/slp/handoff/work/hunks/MATRIX.md` (main checkout, gitignored).
  - The wiring must run the real-pointer check on the chips before it ships (rule: no pointer feature ships with that
    check "not run").
  - Design-only code lives in `AppTests/Support/HunkDesign/` and `HunkDesignSnapshotTests` (render mode only); the
    `git.hunk.*` strings are already in `Git.xcstrings` (EN/VI, extraction "manual") and move into App views when wired.
