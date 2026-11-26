# G1: Kite keeps whole-device-pixel rows; the 24 vs 23 rows of B1 is not a bug (G1 Lead, PO full authority 2026-11-24)
- **Date:** 2026-11-24
- **Author:** G1 Lead, PO full authority 2026-11-24

- *Context:* The TEMB demo showed 24 rows on the Kite engine and 23 on SwiftTerm in the same view. G1-B1 measured
  both engines in a hosted window (`docs/slp/reports/G1-B1.md`). The PTY size and the grid agree at spawn, at the
  first layout and at the first prompt on both engines. The difference comes from the cell height: SF Mono 13 pt is
  15.31 pt. Kite rounds it up to whole device pixels (15.5 pt at 2×, ADR 0031 D6). SwiftTerm v1.19.0 rounds it up
  to whole points (16 pt). Rows differ for some view heights, such as 372–383 pt. The early wrap seen in the demo
  was a separate bug, an EL rule, fixed in G1-B1.
- *Decision:* Keep Kite's rounding. In those heights Kite shows one more full row in the same space. No row is cut,
  and each engine's PTY matches its own grid.
- *Alternatives considered:* Round to whole points as SwiftTerm does. This is a one-line change in
  `TerminalCellMetrics`, but rows would be 3 % taller and no row would be gained. Rejected: matching is not a
  correctness need, and it would change the row count of existing Kite users.
- *Consequences:* Screenshots of the two engines may differ by one row. A test that compares the row counts of the
  two engines must allow for this.
