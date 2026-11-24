# TerminalKit

The terminal engine (`TerminalKit`, `TerminalCore`, `PTYSpawnSupport`) and its embeddable SwiftUI layer
(`TerminalUI`). It depends on `CoreKit` (a local package) and SwiftTerm (pinned). See `docs/DECISIONS.md`,
2026-11-24 (TEMB).

## Embedding one terminal

1. Add the `CoreKit` and `TerminalKit` local packages, and link the `TerminalUI` product.
2. Implement `TerminalEmbedHost` (one `@MainActor` class). It gives the shell environment, the appearance, link
   opening, the secure input policy and shell integration (`nil` gives a plain shell). `shellEnvironment()` must
   return promptly when its task is cancelled.
3. Create a `TerminalSurface` and show it with `TerminalSurfaceView`:

```swift
let host = MyHost()
var configuration = TerminalEmbedConfiguration(loggerSubsystem: bundleID, workingDirectory: folder)
configuration.program = TerminalProgramIdentity(name: appName, version: appVersion) // TERM_PROGRAM
let surface = TerminalSurface(configuration: configuration, host: host)

TerminalSurfaceView(surface: surface, isFocused: $isFocused)
    .task { surface.start() }
```

- Push font, theme or cursor changes with `surface.apply(_:)`. The running session changes in place.
- Map your menus and shortcuts to `surface.perform(_:)` (find, clear, jump to a prompt, scrollback moves). The
  package binds no keys of its own.
- For secure input at password prompts, share one `TerminalSecureInputCoordinator` across the app. Each terminal
  calls `request(tab:policy:isInKeyWindow:)` while it is at a no-echo prompt and `withdraw(tab:)` when it leaves.

`Demo/TerminalEmbedDemo` (target `TerminalEmbedDemo`) is a complete host in about 150 lines. It depends on the
`TerminalUI` product only, and `scripts/check-demo-dependencies.py` keeps it that way.
