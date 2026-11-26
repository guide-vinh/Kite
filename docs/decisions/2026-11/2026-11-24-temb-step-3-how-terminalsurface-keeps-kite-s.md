# TEMB step 3: how `TerminalSurface` keeps Kite's callback order (TEMB Peer B, PO full authority 2026-11-24)
- **Date:** 2026-11-24
- **Author:** TEMB Peer B, PO full authority 2026-11-24

- *Context:* Kite's `launch` wired every new session in a fixed order (exit, bell, command recorder, shell
  integration status, agent state, viewport movability, secret prompt), several of them chaining the callback set
  before. The session lifecycle moves into `TerminalSurface`; that order must not change.
- *Decision:* The surface sets its own `onExit` first, then calls the host's `prepareSession` hook (Kite's
  `wireSession`, the same calls in the same order), then shows the session, then calls `onSessionAttached` (the tab's
  bell, agent and status reset), then starts it; a failure calls `onFailure`. `TerminalSurfaceCallbackOrderTests`
  pins it. Three API additions to plan §3: the host's `sessionConfiguration(...)` (default built from `appearance`;
  Kite keeps `TerminalConfigurationFactory`, so every configuration is byte-identical), `shellIntegration` as a
  `Result` (the install failure reaches the session, S2), and `start(in:launch:)` / `restart(in:)` for a host that
  already holds the environment (Kite's loader; the launch is an autoclosure read only once a shell exists).
- *Alternatives considered:* Wiring after `start()` (rejected: callbacks could be missed and the exit order would
  change); one event enum instead of three hooks (rejected: the hooks run at different points of the order).
- *Consequences:* Kite's `TerminalAppearanceSync` still pushes theme, font and cursor to the sessions itself;
  `surface.apply(_:)` is for other hosts. Kite's ⌘-click links still go through the providers the composition root
  builds; `KiteTerminalHost.open(_:)` declines, since only the package default provider asks it.
