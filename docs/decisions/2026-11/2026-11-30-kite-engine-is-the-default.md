# The Kite engine is the default terminal engine (G1 flip)
- **Date:** 2026-11-30
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by Peer FLIP

- **Context:** ADR 0031 D11 kept SwiftTerm as the default engine and Kite's own terminal behind a beta switch until
  parity (TE-MIG-04, `docs/spec/terminal-emulator.md` §9). G1 (`docs/slp/reports/G1.md`) fixed the two blockers it
  found (B1, B2), re-audited TE-MIG-03, and prepared the flip as commit 338b822a on branch `g1-flip`, to be applied
  only once LC2's terminal rows pass on a `.kite` copy. They now do: the HARNESS2 section of
  `docs/slp/reports/LC2.md` (2026-11-30, harness f7f4a8d6, app 0.1.3 (6) built from ebca72c4) records all 11 G1
  terminal rows (C, D, G, H, I, L, M, N, O, L2.term.pill, L2.term.keys) passing with `ENGINE=kite`, with no Kite
  engine defect found. Its verdict: "G1 gate verdict: passed". The `g1-flip` commit had put its ADR into
  `docs/DECISIONS.md`, which no longer takes entries (ADR 2026-11-26 "one file per decision"), so it is recorded here.
- **Decision:**
  - `AppSettings.terminalEngine` (`terminal.engine`) defaults to `.kite`. A stored choice is kept: a user who chose
    SwiftTerm (or Kite) keeps it; only an absent or undecodable value reads as `.kite`.
  - The Settings > Shell switch reads "Kite terminal" / "Terminal Kite", without "(beta)" / "(thử nghiệm)".
  - SwiftTerm stays selectable (switch off) and pinned until TE-MIG-05 removes it; nothing in it changes.
  - `docs/spec/01-product.md` takes the ADE wording prepared with the flip; TE-MIG-01 states the new default.
  - The live-check harness follows: its switch label drops "(beta)", and 43.1 without `--engine` runs the Kite half
    in the first (default) tab and the SwiftTerm half in a new tab after switching off.
- **Alternatives considered:**
  - Wait for the TE-MIG-04 checklist's week of daily use signed by the user. Rejected: the PO's full authority
    (2026-11-24) and the G1 plan set LC2's terminal rows on `.kite` as the gate, and they pass.
  - Overwrite a stored `.swiftTerm` with `.kite`. Rejected: a deliberate choice must survive an update.
- **Consequences and known limits:**
  - The swiftterm column of the G1 rows was not run again: those rows look for the Kite text area by design
    (AXSLOT), so a SwiftTerm comparison cannot run through them.
  - The OpenKey Telex parts of G and H still need a person: events posted to a PID bypass OpenKey's global event tap.
  - One maximized-terminal screenshot showed an empty terminal (no prompt, only the pill strip) once:
    `build/evidence/LC2/20261130-1103/N.png`. The same state in the next run showed the scrollback and the prompt
    (`20261130-1207/N.png`). Code reading (FLIP, not reproduced): the most likely cause is the T17-mem rule, not a
    rendering defect. `run.log` shows that screenshot was taken while Slack was frontmost (the window's traffic
    lights are grey). A Kite grid view in a window that is not `occlusionState.visible` drops its layer surfaces
    and sets `layer.contents = nil` (`TerminalGridView+Visibility.swift`, `TerminalGridView+Layer.swift`
    `updateLayer()` guard `isOnScreen`). The harness takes screenshots with `screencapture -l <window id>`, which
    captures a covered window too, so it shows the SwiftUI pill strip but an empty grid. When the window becomes
    visible again, `visibilityDidChange()` marks every row and redraws, so a person never sees it. A failure
    screenshot taken while another app covers the copy can show an empty Kite terminal.
  - Users who never touched the switch get Kite's engine in their next new tab after updating; running tabs keep
    theirs.
  - Next: TE-MIG-05 (remove SwiftTerm, its pins and audit target) once the Kite default has run in daily use.
