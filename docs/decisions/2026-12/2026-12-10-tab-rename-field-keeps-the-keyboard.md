# A tab's rename field keeps the keyboard: one field per pill, and a focus loss closes it only after it had the keyboard
- **Date:** 2026-12-10
- **Author:** Peer T05DEEP (Lead's brief, PO full authority 2026-11-24); recorded by Peer T05DEEP

- **Context:** Live row basics2/t05-tabs T25 failed about 1 run in 4 on 0.1.15. In that row, Rename Tab… is picked from
  the menu of a pill that is not selected. Commit 8e65226e (an AppKit field that takes the keyboard as it appears)
  then failed 2 runs out of 2. A diagnostic build (FRTRACE, runs 48561996668 and 48562011524) logged every
  first-responder change while a field was open. It showed that `TerminalTabRenameField.makeNSView` ran twice. The
  first field took the keyboard. The second then took it from the first (`_NSFirstResponderReplacingFieldEditor` was
  the first field). The first field committed, which closed both, and the keyboard fell to the window.
  The cause was `TabStripChipDrag`, which branched on `isEnabled` (false while renaming). The rename selects the pill,
  so its identity changed during the strip's selection animation. The fading copy and the new pill each showed a field.
- **Decision:**
  - `TabStripChipDrag` keeps a single structure. While renaming, only the blocker's drag source is dropped:
    `WindowMoveBlocker(drag: nil)`, and `updateNSView` clears `dragSource`.
  - The rename field is a `FocusOnAppearTextField` that takes the keyboard as it joins the window.
  - `TerminalTabRenameFocus` commits on a focus loss only after the field had the keyboard, and the field ends once.
  - Return commits, Escape cancels, and a click elsewhere commits.
  - Test: `AppTests/TerminalTabRenameMenuHostedTests` (the app's panel with its drag handler).
- **Alternatives considered:**
  - Turn off the selection animation for a rename. This hides the symptom: any other structural branch on rename
    state would bring it back.
  - Ignore the focus loss when another rename field takes the keyboard. This leaves two fields on screen during the fade.
  - Delays or retries. Not allowed by the brief.
- **Consequences:**
  - A view modifier on a chip must never branch on per-chip state that changes together with the selection.
  - While a pill shows its field, its blocker stays behind it, so a drag in the field does not move the window.
