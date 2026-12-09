# The terminal sends the Mac's line-editing keys as Terminal.app does
- **Date:** 2026-12-09
- **Author:** FIXBASICS Peer, under the Supervisor's brief (PO full authority 2026-11-24); recorded by the Peer

- **Context:** BASICS2 bug 4 and MISSING ⌘⌫: ⌥← printed ";3D" at a zsh prompt (the xterm form CSI 1;3D), ⌘← did nothing.
- **Decision:** `MacEditingKeys` (TerminalCore) comes first in `KeyEncoder.encode`: ⌥← ⌥→ ESC b / ESC f, ⌥⌫ ESC DEL,
  ⌘← ⌘→ ⌃A / ⌃E, ⌘⌫ ⌃U, for exactly that modifier, in every cursor mode and Option as Meta setting.
  `TerminalGridView.keyDown` sends ⌘← ⌘→ ⌘⌫ when no menu took them; other ⌘ keys still never reach the program.
- **Alternatives considered:** Only with Option as Meta on: the default (off) is where the bug was. The xterm form:
  readline and zsh's default bindings do not read it.
- **Consequences:** A program that read ⌥← as CSI 1;3D now gets ESC b, as in Terminal.app. zsh binds ⌃U to
  kill-whole-line, so there ⌘⌫ clears the whole line, as with iTerm2.
