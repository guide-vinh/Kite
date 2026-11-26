# Kite terminal beyond parity, first batch (KX; Supervisor decisions)
- **Date:** 2026-11-20
- **Author:** KX; Supervisor decisions

- **Scrollback keys**: ⌘PgUp/⌘PgDn page the scrollback, ⌘Home/⌘End go to the top / back to live, in
  `ShortcutRegistry` for both keymap presets. The SwiftTerm engine wires them only through SwiftTerm's public API from
  TerminalKit (no patch to the package); if that API cannot do it, the menu items and shortcuts are disabled on
  SwiftTerm tabs, never a silent no-op. Reason: PgUp/PgDn/Home/End go to the program, so no key paged the scrollback
  (KX survey #1).
- **"New output below" pill** while the viewport is scrolled up, after the keys: semantic colours, light and dark,
  EN/VI; clicking it returns to live. Reason: streaming agent output arrives unseen while the user reads above.
  Built in KX-05 as FR-TERM-87.
- **DEC mode 2031 / `CSI ? 996 n` colour-scheme reports** on the Kite engine. Reason: agents that pick a palette at
  start are told when macOS appearance changes (KX survey #5).
- **Codex ⇧↩ as ⌃J waits** for LC1 A-2, which runs only after the PO says go. `codex` is on this machine's PATH (read-only `command -v` check).
- **Deferred:** turn marks inside an agent session (next batch candidate), Kitty keyboard protocol (Q4 stands),
  ⌥-click cursor move, an OSC 52 write setting.
