# SwiftUI sheets name their default and cancel buttons to assistive apps through a small AppKit anchor
- **Date:** 2026-12-02
- **Author:** A11Y Peer, under the Supervisor's brief (PO full authority 2026-11-24)

- **Context:** LIVE5 found that the coordinator's introduction sheet (HUBINTRO) exposes no `AXDefaultButton` and no
  `AXCancelButton`. A hosted probe confirmed it. The sheet's window is SwiftUI's `SheetPresentationWindow`, and its
  buttons are SwiftUI accessibility elements, not `NSButton`s. So `.keyboardShortcut(.defaultAction/.cancelAction)`
  binds Return and Esc but sets no `defaultButtonCell`, and the window reports neither attribute. VoiceOver users
  therefore have no "default button" to jump to or press.
- **Decision:** `SheetAccessibilityButtons` (an `NSViewRepresentable` in the sheet's background) and its
  `SheetAccessibilityButtonsView` find the two buttons by their accessibility identifiers in the window's
  accessibility tree. They do this when the view joins the window and again when `accessibilityEnabled` changes. They
  retry every `Timing.sheetAccessibilityButtonsRetry` and give up after `Limits.sheetAccessibilityButtonsAttempts`
  tries, because the tree is built after the first layout. Once both buttons are found, the view sets
  `accessibilityDefaultButton` and `accessibilityCancelButton` on the sheet's window. `CoordinatorIntroSheet` uses it
  with Start and Cancel. `CoordinatorIntroAccessibilityHostedTests` checks the attributes, the presses on them, and
  Esc and Return. A sabotage run with the anchor removed failed 4 expectations.
- **Alternatives considered:** Hosting real `NSButton`s for Start and Cancel: this changes the look and the focus
  ring, and it is a larger change than the defect. A proxy `NSAccessibilityElement` standing in for each button:
  VoiceOver would then report two elements for one button. Subclassing the sheet's window: SwiftUI owns that class
  and it is private.
- **Consequences:** Any other SwiftUI sheet with a Return default can opt in with one line. Send to Coordinator…
  (`HubHandoffSheet`) has no Return default on purpose, so it is left as it is. If a future SwiftUI release sets the
  attributes itself, the anchor still works and can be removed.
