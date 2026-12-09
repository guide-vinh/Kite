# Handover checklist

Every task is handed over with `HANDBACK.md` ([template](handback-template.md)) in its task folder, beside `BRIEF.md`.
`scripts/handover-check.sh <branch or commit> --work <task folder> [--base <ref>]` judges it, also
`make handover-check REF=… WORK=… BASE=…`. It takes about two minutes, most of it H01.

- One row per id: PASS, FAIL or N/A. One FAIL refuses the hand-over. A missing answer is a FAIL.
- Only what the branch adds or changes is judged. Old debt in changed files is listed.
- N/A needs a reason of at least three words and is listed for the Supervisor. Allowed for H11, H12, H13, H22 and H24. The
  UI ids (H19, H20, H21, H25 to H28) share one line, `UI: N/A, reason`, refused when the branch changes `App/`, EditorKit or
  TerminalKit sources.
- Only the brief can accept an exception: `Accepted: H19 attention/h1-split: reason`. The name after the id is the row, the
  path or, for other ids, the word in the table's last column. Accepted exceptions are listed too.
- The result is in `build/handover-results/<sha>.txt`. Pushing main needs it (`scripts/pre-push-gate.sh`).

## Judged by the script

| Id | Requirement | How | Comes from | Name |
| --- | --- | --- | --- | --- |
| H00 | The task folder holds the brief and a hand-back about this commit. | `Tip:` line | New with this checklist | documents |
| H01 | The source guards pass: structure, catalog keys in English and Vietnamese, and the others. | `make test-app-sources` on a clean checkout | REGROUP, 2026-12-09 | guards |
| H02 | No Swift file grows over 300 lines. | Lines now and at the base | CLAUDE.md 3 | path |
| H03 | No function grows over 40 lines. | Length now and at the base | CLAUDE.md 3 | path |
| H04 | A Swift file holds one type; private helpers do not count. | Top-level types, new ones only | CLAUDE.md 3 | path |
| H05 | No force unwrap, `try!`, `as!`, `print`, `static shared`, `fatalError` without a comment, or TODO. | Added lines of app sources, without comments and strings | CLAUDE.md 3, 6, 9.5 | path |
| H06 | No path of one machine in the app. | `/Users/`, `/opt/homebrew`, `/usr/local/` in string literals | CLAUDE.md 4 | path |
| H07 | Text for the user comes from a String Catalog. | Literals given to SwiftUI views, `String(localized:)` and AppKit alerts | CLAUDE.md 4 | path |
| H08 | Every `try?` has a comment that says why. | Same line or three lines above | CLAUDE.md 6 | path |
| H09 | No new dependency. | Package manifests, `project.yml`, pin files | CLAUDE.md 2 | path |
| H10 | Shortcuts are defined in `ShortcutRegistry` only. | Key literals elsewhere | CLAUDE.md 4 | path |
| H11 | Changed app code comes with changed tests. | Diff, or a reason | CLAUDE.md 8 | a test |
| H12 | Changed app code comes with a spec entry. | Diff, or a reason | HANDOVER brief | a spec entry |
| H13 | Changed app code comes with an ADR. | Diff, or a reason | DEFECTS0116 wrote none for two of three defects | an ADR |
| H14 | The gate passed on exactly this commit. | `build/gate-results/<sha>.txt` | DROPOPEN, handed over without a gate | gate |
| H15 | Nothing is left uncommitted. | `git status` in the worktree that has the commit | HANDOVER brief | tree |
| H16 | The branch contains the current base. | `git merge-base` | HANDOVER brief | base |
| H17 | Every commit has a Conventional subject and both trailers. | Each commit after the base | CLAUDE.md 9.6 | short sha |
| H18 | Nothing outside the stated paths changed. | `Paths:` of the brief, else of the hand-back | TREEFILES: a formatter touched 103 unrelated files | path |
| H19 | Every hosted row passed. A FAIL that later passes with nothing changed is still a FAIL. | `results.txt` of each `Run:` | The live-pointer job was green with failed rows | row |
| H20 | The last run, and the last result of every row, has the app code that is handed over. | Commit of the run against this one | DROPOPEN: the standard list ran on an older commit | code |
| H21 | The whole standard list passed on this app code. | `PART1` and `PART2` of `idle-window.sh` | DEFECTS0116: `IW.chatdrop` was not run, the wrong file went to Chat | row |
| H22 | The new check failed without the fix. | The FAIL row of a `Control:` run, or the failed test in a log | DEFECTS0116: a control that did not show the defect | control |
| H23 | The tokens are within the brief's cap. | The transcript, cache included | TREEFILES: about 72M against 40M | tokens |

## Judged by evidence

The hand-back answers; the script checks that the answer is complete and that everything in `[brackets]` exists. A row
named there must have passed on the handed-over app code. Whether the answer is true is for the Supervisor to judge.

| Id | Requirement | The answer needs | Comes from | Name |
| --- | --- | --- | --- | --- |
| H24 | The PO's words and what now happens instead. | A quote that is in the brief, then `now:` | HANDOVER brief | words |
| H25 | Every place where the same action is possible is done or ruled out. | tree, editor, tab strip, terminal, Chat, Welcome, Dock, menu bar, menus, shortcut | DEFECTS0116: rows dragged to Chat | surfaces |
| H26 | Every window state is done or ruled out. | closed, minimised, hidden, full screen, second window, Split, Tabs, relaunch, dark, Vietnamese, keyboard only | DOCKREOPEN: minimised and closed windows | states |
| H27 | Old features on the same view still work. | At least one row of a run | DEFECTS0116: rows dragged to Chat | features |
| H28 | Screenshots were looked at, visible defects are listed. | A screenshot, then `defects:` | UI brief checklist | screenshots |
| H29 | What was not run is listed. | The list | UI brief checklist | list |
| H30 | Nothing ran against the PO's apps, screen or files. | `kept`, or what happened, which is a FAIL | DEFECTS0116: real drags on the PO's Mac | mac |
| H31 | The rules no script judges were reviewed: named constants, colours, fonts, settings keys, layers, logging. | What was found | CLAUDE.md 3, 4, 6 | rules |

## Pushing main

With the gate hook installed, every commit that a push adds to main needs a passing handover record or one that follows
it. A record covers the commits between its base and its commit. Exempt, judged from the commit's diff and not its message:
- a commit that changes only files under `docs/` and `*.md` files at the top level;
- a release commit: only the `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` lines of `project.yml`;
- a merge whose tree is what git makes of its two parents without a conflict. Both parents need their own cover.

A rebase or a squash makes new commits: run the gate and the check again. The bypass is the gate's, `git push --no-verify`.
