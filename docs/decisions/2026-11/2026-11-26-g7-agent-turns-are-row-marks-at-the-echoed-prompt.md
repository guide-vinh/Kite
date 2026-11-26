# G7: agent turns are row marks at the echoed prompt, Kite's engine only (G7 Peer; Supervisor, PO full authority 2026-11-24)
- **Date:** 2026-11-26
- **Author:** G7 Peer; Supervisor, PO full authority 2026-11-24

- **Context:** ADE roadmap G7 (`docs/slp/plans/ADE-roadmap.md`): in a long Claude Code or Codex transcript the user
  wants to find "what I asked" and "where the answer starts". Kite marks a turn at each ↩ the user submits to an agent
  on the normal screen, with Previous / Next commands. Risks named by the brief: false marks (multi-line prompts, ↩ at
  the shell prompt, the alternate screen), and marks that must survive trimming, resize and reflow.
- **Decision:**
  - A turn is a bit in the row's shell marks (`TerminalShellRowMarks.isAgentTurn`, beside OSC 133's `A`/`C`/`D`), so it
    moves with the row, enters the scrollback and its mark index with it, leaves with it when the caps drop the line,
    and is merged by reflow like a prompt mark. No separate line list to keep in step.
  - Where it goes: the topmost row the agent prints on within `TerminalKitTiming.agentTurnWindow` (1.5 s) after the ↩
    (`TerminalAgentTurnRule.movesCandidate`, `TerminalScreen+AgentTurns`). Ink (Claude Code) reprints its live area from
    its top, where the submitted prompt lands in the transcript; ratatui (Codex) inserts the prompt as history above its
    viewport. The cursor row is the agent's input box for both, so it is not used. While the window is open the mark is
    a pending bit; ED 2 / ED 3, a screen switch, Clear Terminal and a resize close the window first (a repaint's first
    row is no turn), RIS drops it.
  - When: `TerminalAgentTurnRule.armsTurn` on the bytes the Return / Enter key encoded (only CR or CR LF: ⇧↩ and ⌥↩ as
    Meta send ESC CR, ⌃J sends LF, so a new line in a multi-line prompt is no turn), the normal screen, and a program
    other than the shell in the foreground at that moment (one non-blocking `tcgetpgrp` before the bytes are written:
    an ↩ at the shell prompt that starts `claude` is a command block, not a turn). The inspector then reads the
    foreground off the main actor; Claude Code or Codex keeps the turn, any other program cancels it.
  - Previous / Next Agent Turn (View menu, ⌥⌘↑ / ⌥⌘↓ in both presets, `.terminal` context): the turn becomes the top
    row (on screen when clamped at the live bottom); a jump right after a jump steps from the turn it landed on
    (`TerminalAgentTurns.target`). The row cue (`TerminalTurnCueView`) tints the whole row with `controlAccentColor` at
    22 % for 0.9 s, then fades in 0.35 s (no fade with Reduce Motion); it takes no clicks, no focus, and needs no hover.
    No bar at the row's edge: the first column starts at the view's edge, and a bar covered the agent's `>` in the
    first render.
  - SwiftTerm: no turns (`supportsAgentTurns == false`); the items are disabled there with the help tag "Needs the Kite
    terminal engine". Its buffer lines have no room for Kite's marks, and keeping a line list in step with its trimming
    and reflow would need hooks SwiftTerm does not have (patching it is not allowed); the default flips to `.kite`
    after G1.
  - Restore: a restored tab's output is replayed as plain text, which carries no marks (prompt marks are not restored
    either), so turns are not restored; new turns are marked from the next ↩.
- **Alternatives considered:** Mark the cursor's row at ↩: rejected, it is the agent's input box, which both agents
  redraw in place (the mark would follow the box, not the transcript). Keep absolute line numbers in a side list:
  rejected, every scroll-region move, trim and reflow would need its own update, which the row bit gets for free. Detect
  the prompt by matching the typed text: rejected, it keeps the user's text and breaks with any echo change. Mark at the
  first print after ↩ only: rejected, Codex may redraw its composer before it inserts the history line. A cached
  "agent running" flag from the rail's poller: rejected, it is seconds stale (a `claude` started from the prompt, or one
  that just quit, would give false marks).
- **Consequences:** FR-TERM-103 (Partially until a live check with real Claude Code in classic mode and Codex) and
  FR-TERM-104 (Verified). Watch in the live check: a Claude Code full redraw (ED 2 + ED 3 on resize) clears earlier turns
  with the scrollback, as it clears the text; a prompt submitted while the agent still streams may be marked at the
  answer line printed first in that window. G8 (Codex ⌃J) needs no change here: LF is already no submit.
