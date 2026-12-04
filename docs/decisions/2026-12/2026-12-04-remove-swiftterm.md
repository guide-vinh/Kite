# SwiftTerm is removed; Kite's own terminal engine is the only engine (TE-MIG-05)
- **Date:** 2026-12-04
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by Lead TE-MIG-05

- **Context:** Kite's own engine has been the default since 2026-11-30 (decision
  `2026-11/2026-11-30-kite-engine-is-the-default.md`, the G1 flip). No terminal defect has been reported since
  TE-MIG-04, so the Supervisor decided to do TE-MIG-05 (`docs/spec/terminal-emulator.md` §9): remove SwiftTerm, its
  pins, plugin flag, Metal prerequisite and audit target. ADR 0031 D11 had kept SwiftTerm selectable until then;
  ADR 0002 pinned it.
- **Decision:**
  - `Packages/TerminalKit` no longer depends on SwiftTerm. Its `Package.resolved` is deleted (no kit has a remote
    dependency). Deleted with it: `SwiftTermSession*`, `SwiftTermSessionProvider`, the SwiftTerm view
    (`KiteTerminalView*`), `TerminalDelegateProxy*`, `ProcessExitRelay`, the input filters that only fed SwiftTerm's
    parser (`TerminalKittyKeyboardFilter`, `TerminalAgentOSCFilter`), `TerminalCursorStyleScanner`,
    `SwiftTermRestoredFeed`, and every test that only tested SwiftTerm. Parity tests keep their Kite half.
  - TerminalUI: `TerminalSurfaceEngine` and `TerminalEmbedConfiguration.engine` are removed; the package default
    provider is `KiteTerminalSessionProvider`.
  - App: the `terminal.engine` setting (`AppSettings.terminalEngine`, `TerminalEngineChoice`), the Settings switch
    and `EngineSwitchingTerminalSessionProvider` are removed; `AppEnvironment` builds the Kite provider directly.
  - Migration: nothing reads `terminal.engine` any more, so a stored value (`"swiftTerm"` or `"kite"`) is ignored and
    every new tab runs the Kite engine with no error. A test covers a stored `"swiftTerm"`. The stale key stays in
    the user's defaults (harmless; nothing writes it).
  - Build: `make verify-pins` checks the app lockfile (Sparkle) only, fails if a resolve writes a kit lockfile, and
    lets Xcode rewrite a `workspace-state.json` that still names a removed package (an existing checkout keeps
    SwiftTerm's entry otherwise). `make audit` checks Sparkle only. `make resolve` is removed.
    `-skipPackagePluginValidation` is removed from every xcodebuild call (only SwiftTerm's build plugin needed it).
  - The live-check harness loses `ENGINE=` / `--engine swiftterm`; it no longer writes `terminal.engine`.
  - `CLAUDE.md` §2 and `THIRD-PARTY-NOTICES.md` no longer list SwiftTerm. ADR 0002 is superseded by this decision.
- **Alternatives considered:**
  - Keep SwiftTerm selectable as a fallback for one more release. Rejected: no defect was reported since TE-MIG-04,
    and every terminal fix had to be made and tested twice.
  - Rewrite a stored `"swiftTerm"` to `"kite"` on launch. Rejected: nothing reads the key, so ignoring it is enough
    and writes nothing to the user's defaults.
- **Consequences:**
  - One engine to fix and test; the app no longer links SwiftTerm or clones it when packages resolve.
  - The GitHub-hosted gate's bootstrap still installs the Metal Toolchain when missing (`.github/workflows/gate.yml`).
    Kite has no `.metal` sources, so it should no longer be needed; it was left in place while the hosted-gate fix
    (HOSTEDFIX) owns that workflow. Follow-up: remove it once a hosted run without it is green.
  - Measured on this machine (clean Debug `make build`, same derived-data path, PO using the machine): see the
    TE-MIG-05 handoff `docs/slp/handoff/work/temig05/STATE.md` for build time and app size before and after.
