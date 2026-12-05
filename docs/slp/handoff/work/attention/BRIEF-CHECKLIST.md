# UI brief checklist (Supervisor, 2026-12-05). Paste into every UI brief; reject hand-backs that skip it.
Origin: PO 12-05 "em có thể fix rất nhanh root cause nhưng đã bỏ sót ở khâu tư duy và test".

## Thinking (before code)
1. Containers: which views does this change move, hide or resize (bottom panel, sidebar, editor area, toolbar)?
   grep everything rendered inside them and re-route or confirm each is still reachable.
2. State: list every UI state the change adds or touches. For each: saved across relaunch? (yes / no + ADR).
   Default is yes for anything the user set on purpose (layout, maximize, full screen, panes, active tab).
3. Interactions: which existing features act on the same views or state (links, find, copy/paste, drag,
   maximize, split panes, Chat, resume, ⌘`)? Each one gets a matrix row.

## Testing (matrix columns, every row)
Split layout · Tabs layout · split editor (right pane) · macOS full screen · quit+relaunch · update relaunch
(AR path) · second window · dark + Vietnamese where text is visible. Prune only with a one-line reason.

## Proof
- Live check in background mode on the copy (secondary screen); pointer/keys on the hosted runner.
- A control run without the fix must fail the new check (proves the check sees the bug).
- Hand-back lists cells run / pruned / not run. "Not run" on a pointer row blocks shipping.
