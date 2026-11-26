# T13 reflow merged; PTY exit flake fixed (test-only)
- **Date:** 2026-11-05
- **Author:** Not recorded.

- Supervisor gate on main: exit 0 (TerminalCore 387, TerminalKit 327, App 981); `PseudoTerminalExitTests` looped 30/30 green by the Supervisor.
- Accepted Lead decisions (`docs/slp/reviews/T13-reflow.md`): full-screen grids anchor at the bottom and pull rows back from scrollback on widening, otherwise top-anchored; a whole-row erase ends the continuation above; a wrap-padding mark (4 T4 goldens changed, replay goldens unchanged); exact round-trip fuzz only for full-screen inputs; content more than rows−1 below the anchor is dropped on reflow. Reflow of 10k×120 ≈ 0.35 s debug — measure in T17.
- Step 27 piece B: `sidebarMinWidth` 220 (Vietnamese navigator), `mainAreaMinHeight` 144; NavigationSplitView divider hidden by alpha 0 on its AppKit subview (temporary until Kite's own split view); doubled-shell seam not verified live (no Screen Recording permission in the agent environment) — user to look when it ships.
