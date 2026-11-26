# TEMB: Kite's terminal state views stay in the App; the package ships a plain default (TEMB Lead, PO full authority 2026-11-24)
- **Date:** 2026-11-24
- **Author:** TEMB Lead, PO full authority 2026-11-24

- *Context:* Step 2 could not move `TerminalErrorView`, `TerminalLoadingView`, `TerminalFallbackNoticeView`,
  `TerminalExitBarView` and `TerminalBellFlashOverlay`: they use Kite's themed palette, `uiScale` and the shared
  state views. Moving them as they are would pull Kite design tokens into `TerminalUI`.
- *Decision:* Those five views stay in the App. `TerminalSurfaceView` draws the terminal and takes the host's status
  chrome (error, loading, exit, bell) through a view-builder parameter. A convenience initializer uses a plain
  default built from semantic system colors and the package's own strings, for hosts with no chrome of their own.
  Kite passes its existing views, so its look is unchanged. No `TerminalUIStyle` token protocol for now.
- *Alternatives considered:* A host-supplied `TerminalUIStyle` in `TerminalAppearance`, so the Kite views can move.
  Deferred: it is the same design-token problem as step 7 (the tab strip), would change how Kite's views read their
  colors, and needs a full render audit. Revisit it together with step 7.
- *Consequences:* A host gets working error and exit states for free, in system style. Kite's state views keep their
  pixels. The package holds no Kite tokens, and the boundary guard enforces that.
