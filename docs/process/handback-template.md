# HANDBACK: <task>
<!-- Copy to the task folder as HANDBACK.md and fill it in while working. Requirements: handover-checklist.md.
[brackets] name evidence: [run], [run:row], [run:file], [file], [file:text in it], [file:line]. A file is looked for in the
task folder, the main checkout and the handed-over commit. An answer may go on over several lines, without an empty one.
A <placeholder> left in an answer counts as no answer. One line per run; Control: is a run without the fix. -->
Tip: <sha>
Transcript: <agent-id, the transcript's file name without .jsonl>
Paths: <only when the brief has no Paths: line, e.g. App/Views/ AppTests/ docs/>
Run: <name> <run id>
Control: <name> <run id>

<!-- H11 tests, H12 spec, H13 ADR: no line when the branch has them, else `H11: N/A, reason`.
Without UI changes: delete H25 to H28 and write `UI: N/A, reason`. -->
H22: <the check that failed without the fix: [control:row] or [control.log:TestName]>
H24: "<the PO's words, as in the brief>" now: <what happens instead>
H25: tree: done [<run:row>]; editor, tab strip: ruled out, <reason>; <also terminal, Chat, Welcome, Dock, menu bar, menus, shortcut>
H26: Split, Tabs: done [<run:row>]; closed, minimised, hidden: ruled out, <reason>;
  <also full screen, second window, relaunch, dark, Vietnamese, keyboard only>
H27: <old features on the same view> [<run:row>]
H28: [<run:folder/picture.png>] <what was looked at> defects: <what is visibly wrong, or none>
H29: <what was not run>
H30: <kept: how the PO's apps, screen and files were left alone; or what happened>
H31: <constants, colours, fonts, settings keys, layers, logging: what the review found>

## What changed, root cause, decisions, limits
<free text, short>
