# Return confirms Move to Trash; irreversible deletes keep Cancel as the visible default
- **Date:** 2026-12-11
- **Author:** Supervisor (PO full authority 2026-11-24); recorded by Peer SMALLUX

- **Context:** S19 (docs/slp/handoff/work/basics2/BUGS-0117.md, run 48736091741, a13, A3.script-10.png): the tree's
  Move to Trash question had no default button, so Return closed it without trashing and nothing looked default.
  HIG allows Cancel as the default only when it looks default.
- **Decision:** "Move to Trash" is the default button of the tree's confirmation (`FileActionsPresenter`,
  `.keyboardShortcut(.defaultAction)` on the destructive button): Return confirms, Esc cancels, as in Xcode and
  VS Code. The item goes to the Trash and can be put back. The same rule for the app's other delete confirmations:
  every one has a visible default button; a reversible move to the Trash defaults to the action, an irreversible
  delete to Cancel. Command History's Clear History (`CommandHistoryDialogs`) gets Cancel as its default (it had
  none); Remove Worktree… already has Cancel as the default (`WorktreeRemovalAlerts`). The git discard card is a
  popup card, not an alert, and loses changes for tracked files: unchanged.
- **Alternatives considered:** Cancel as the visible default for Move to Trash (HIG-safe, but unlike Xcode and VS Code
  and slower for an undoable action). Leaving no default (the defect).
- **Consequences:** a second Return after ⌘⌫ trashes the selection; the Trash undoes it. Proof:
  `FileTreeTrashKeyTests.moveToTrashIsTheDefaultButton` (fails on 4d805660) and the live step
  `scripts/live-check/audit3/steps/smallux/u01-trash-hint.steps` rows U01/U02.
