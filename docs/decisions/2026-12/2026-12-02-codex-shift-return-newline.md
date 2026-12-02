# Shift-Return sends ⌃J while Codex has the terminal's foreground
- **Date:** 2026-12-02
- **Author:** Peer CODEXNL (ADE roadmap G8), under the Supervisor's PO full authority (2026-11-24)

- **Context:** ADE roadmap G8 (`docs/slp/plans/ADE-roadmap.md`), blocked on a live result. FR-TERM-28 sends ESC CR
  for Shift-Return (switch on), which Claude Code reads as a new line; whether Codex does was never measured.
- **Measurement (Codex CLI 0.160.0, pty 120×40, `TERM=xterm-256color`):** started from a scratch script in an empty
  folder with session-only `-c` overrides (no update check, a model provider pointing at a closed local port, so no
  submit could reach a model; `~/.codex/config.toml` unchanged, checked by hash). At startup Codex sets bracketed paste
  (`CSI ? 2004 h`), resets modifyOtherKeys (`CSI > 4 ; 0 m`), pushes kitty flags 7 (`CSI > 7 u`) and asks for them
  (`CSI ? u`, unanswered, as Kite's emulator swallows it), focus reports (`?1004`), DA1, synchronized output (`?2026`),
  the alternate screen (`?1049`) and SGR mouse (`?1000/1002/1003/1006`). Typing `a`, the candidate, then `b`:

  | Bytes after `a` | Result |
  |---|---|
  | ESC CR (`1B 0D`, Kite today), one write | new line |
  | ESC CR, typed 50 ms apart from the letters | new line |
  | ESC, then CR 0.3 s later | **submits** `a` |
  | ⌃J (`0A`) | new line (also 50 ms apart) |
  | `CSI 13 ; 2 u` | new line |
  | `CSI 27 ; 2 ; 13 ~` | nothing (`ab` on one line) |
  | CR (control) | submits |

- **Decision:** with the switch on and Codex in the foreground, Shift-Return sends ⌃J
  (`TerminalShiftReturn.codexNewlineBytes`); Claude Code, a shell and every other program keep ESC CR; the switch off
  keeps the engine's CR. Both engines read the foreground agent at the key, synchronously: `tcgetpgrp` on the pty
  master plus libproc (`LibprocForegroundProcessInspector.foregroundAgent`, `PseudoTerminal.foregroundAgent`,
  `SwiftTermSession.foregroundAgentNow`), the same non-blocking calls as `foregroundOwner` (G7). The agent rule is
  the pills' rule, moved to CoreKit as `TerminalForegroundActivity.agent`; App's `TerminalAgentKind.detect` calls it.
- **Alternatives considered:** keep ESC CR for Codex (it works in one write, but a split delivery reads as Esc then
  Return and submits a half-written prompt; ⌃J is one byte and Codex's documented new-line key). `CSI 13 ; 2 u`
  (works, but is a kitty sequence Kite does not otherwise speak and other programs would read as garbage if the agent
  check were wrong). An async foreground check at the key (the ⌘V image path) would let keys typed after ⇧↩ overtake
  its bytes. Using the rail poller's cached agent set would be wrong for up to a poll interval after Codex starts.
- **Consequences:** a mistaken detection sends ⌃J to some other program (a shell reads it as Return). The check runs
  only on Shift-Return with the switch on. Live check left: a real Kite tab with Codex (LC1).
