# The terminal becomes embeddable: a `TerminalUI` product in `Packages/TerminalKit` (TEMB; Supervisor, PO full authority 2026-11-24)
- **Date:** 2026-11-24
- **Author:** TEMB; Supervisor, PO full authority 2026-11-24

- *Context:* The PO wants Kite's terminal usable by another macOS app. The engine (`TerminalCore`, `PTYSpawnSupport`,
  `TerminalKit`) already builds as a standalone package. But 127 App files (7.2k lines) still hold the terminal's
  SwiftUI host, tab lifecycle, secure input and strings, entangled with Kite settings, AI sessions and design tokens.
- *Decision:* Add a `TerminalUI` library target to the TerminalKit package. Its public surface is one view
  (`TerminalSurfaceView`), one session controller (`TerminalSurface`), a fixed `TerminalEmbedConfiguration` and a
  `TerminalEmbedHost` protocol. Through that protocol the host decides the environment, appearance, link opening,
  secure-input policy and shell integration. The host maps shortcuts to `perform(_:)`. TerminalKit keeps depending
  on CoreKit. The `Kite*` engine names stay. A `TerminalEmbedDemo` app target that depends only on `TerminalUI`, and
  an import-boundary test (`PackageBoundaryTests`), keep the package honest. The tab strip stays in the App for now.
  Steps 1-6 of `docs/slp/plans/TEMB-plan.md` approved; step 7 (the tab strip) deferred until a real second host
  needs tabs.
- *Alternatives considered:*
  - Protocols into TerminalKit. Rejected: ProcessKit and the App would depend on a feature kit (CLAUDE.md §2).
  - A separate `TerminalContracts` package. Rejected for now: about 70 files change and no host needs it yet.
  - Renaming the `Kite*` types. Rejected: about 760 references and the spec ids change, for no behavior change.
  - Moving the tab strip now. Deferred: it makes 66 references to Kite design tokens and would need its own token
    protocol and a full render audit.
  - A separate repository. Rejected: it adds a version pin and a release process for one consumer.
- *Consequences:*
  - A host embeds one terminal with two local packages and SwiftTerm.
  - Kite's `TerminalTab` wraps a `TerminalSurface`, and Kite's features (agents, attention, menu bar, restore) stay in
    the App.
  - Terminal strings split between `TerminalUI.xcstrings` and `Terminal.xcstrings`.
  - `make build` also builds the demo.
  - Building the demo registers `com.kite.TerminalEmbedDemo` with LaunchServices, as every Xcode app build does, and
    the demo's hosted test windows show on screen for about 6 s during `make test`.
  - A later host that wants tabs needs step 7.
