# Step 50 X1: kitty keyboard protocol stays off on SwiftTerm (Supervisor approved)
- **Date:** 2026-11-16
- **Author:** Supervisor approved

- **Decision:** `TerminalKittyKeyboardFilter` removes `CSI > n u`, `CSI < n u`, `CSI = n ; m u` and `CSI ? u` from
  program output before SwiftTerm parses it, so the protocol never turns on and programs detect it as unsupported.
  Both engines now send ⌃C as 0x03 and ⇧↩ as ESC CR (switch on) or CR (off).
- **Reason:** measured on SwiftTerm 1.19: with any flags pushed, ⌃C goes out as `CSI 99;5u`, which the pty line
  discipline does not turn into SIGINT; a cooked-mode child under a program that pushed flags could not be
  interrupted (`SwiftTermKittyInterruptTests`). SwiftTerm's CSI handlers are internal, so a feed filter is the only
  unpatched way.
- **Trade-off and planned fix:** Codex (crossterm) gets ESC CR for ⇧↩, read as Alt+Enter. If LC1 A-2 shows this does
  not insert a newline in Codex, ⇧↩ sends ⌃J (0x0A) in tabs whose foreground process is `codex`.
- **Keys:** no-⌘ main-menu keys other than ⌃Tab, ⌃⇧Tab, ⌃`, ⌃⇧` and ⌥F12 are withdrawn while a terminal has focus
  (`ShortcutContext.globalExceptTerminal`), so ⌃_ and the other agent keys reach the program.
