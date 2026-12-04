# No Writing Tools over code: the editor's text view turns them off
- **Date:** 2026-12-04
- **Author:** Supervisor decision (AUDITFIX follow-up); recorded by the AUDITFIX Peer

- **Context:** AUDITFIX found the system Writing Tools button (`WTAffordanceWindow`) over code selected in the editor.
  Rewriting code with Writing Tools is never what a user wants there, and the floating button covers code.
- **Decision:** `EditorViewFactory` sets `writingToolsBehavior = .none` on the editor's `EditorTextView` (macOS 15+,
  behind `#available`; the app targets macOS 14), next to the other substitutions it turns off. Plain-prose fields
  (the commit message, the Chat composer) keep the system default. The terminal (`TerminalGridView`, SwiftTerm's view)
  is not a text-checking client (no `NSTextInputTraits`/`NSTextCheckingClient`, no services requestor), so the system
  offers it no Writing Tools and nothing is set there. The diff columns are custom views, likewise.
- **Alternatives considered:** `.limited` (no inline rewrite, panel only): still offers rewriting code. None others.
- **Consequences:** test `EditorTextViewTests.writingToolsAreOff`. If the terminal ever adopts `NSTextInputTraits`,
  give it `writingToolsBehavior = .none` too.
