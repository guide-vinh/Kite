# G6: context over time is sampled in memory per agent process; the warning reuses the bar's 80% threshold (G6 Peer, PO full authority 2026-11-24)
- **Date:** 2026-11-25
- **Author:** G6 Peer, PO full authority 2026-11-24

- *Context:* G6 asks for a sparkline of an AI session's context and a "near the window" warning on the sessions board
  and menu bar rows, with no cost shown, nothing fake when usage is unknown, and the samples in memory only.
- *Decision:*
  - A pure `AgentContextSampler` per terminal tab, fed by the probe round that already reads the facts (FR-TERM-89),
    on the panel's injected clock: one sample per 30 s at most (`Timing.agentContextSampleInterval`), unchanged values
    skipped, 120 samples kept (`Limits.agentContextSampleCap`), only with a known and trusted window.
  - The series key is the terminal session plus the agent process (pid and start time), so a new agent or a resumed
    session (G4) starts over. While the facts are not read (no menu bar icon, no board) the series is kept but not
    fed; it is forgotten when the tab's agent ends or the shell restarts.
  - The sparkline is evenly spaced per sample (each change), on a fixed 0…100% scale, ending at the current value.
  - The warning ("Near limit", triangle glyph, VI "Gần giới hạn") starts at `Limits.agentContextNearWindowFraction`,
    set to the bar's existing warning fraction (80%), so colour, glyph and word change together. It sits on the shared
    context line, so the board and the menu bar get the same piece.
- *Alternatives considered:*
  - Plotting by wall time. Rejected: a session idle for an hour would draw a long flat line and squeeze the changes
    that matter into a few pixels.
  - Sampling every probe round (2 s). Rejected: 120 samples would cover 4 minutes.
  - A separate, higher warning threshold (e.g. 90%). Rejected: the bar would turn amber with no word for 10 points.
  - Keeping a series across a resume by session id. Rejected by the brief: a resumed session starts a fresh series.
- *Consequences:*
  - The series has gaps while nobody looks (sampling runs only while the facts are wanted).
  - The context line gets wider by the sparkline (36 pt) and, near the window, the warning; the text after it is cut
    sooner in the 360 pt menu bar panel.
