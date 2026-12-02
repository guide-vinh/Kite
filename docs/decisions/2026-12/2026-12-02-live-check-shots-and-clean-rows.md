# Live checks take screenshots only with the copy in front, and every row starts without remembered tabs
- **Date:** 2026-12-02
- **Author:** Supervisor, PO full authority 2026-11-24 (brief HARNESS3); recorded by the HARNESS3 Peer

- **Context:** ADR 2026-11-30-kite-engine-is-the-default: one live-check screenshot showed an empty Kite terminal
  because it was taken while another app was in front (`screencapture -l` captures a covered window, and the Kite
  terminal does not draw while covered). LC2 / HARNESS2: rows that open a fixture an earlier row used got that row's
  terminal tabs back (6–7 pills, "Restored" lines), so rows were not independent.
- **Decision:** `CaptureGuard` (LiveCheckCore) decides before every `WindowScreenshotter` capture: the strict combined
  frontmost reading (`FrontmostAppReader`) must be the copy (`com.kite.app.agentcheck`) and the window on screen;
  otherwise nothing is captured and the reason ("screenshot skipped: …") is logged and noted on the result line. Only
  the copy's window is ever captured, by its window id. Before every row, `RowStartCleaner` deletes
  `terminal.openTabs` (`RowStartCleanup`) from the copy's own domain and reads the domain back with `defaults export`;
  a key still stored fails the row. "Restore terminal tabs" stays on, so V1.restore and 43.5 still test restoring
  inside their own row.
- **Alternatives considered:** capture a covered window by id anyway (rejected: that is the misleading empty-grid
  shot); turn "Restore terminal tabs" off before launch (rejected: breaks the rows that test restoring); a full
  relaunch per row (rejected: slow, and every launch can take focus).
- **Consequences:** a failing row whose copy was not in front has no screenshot, only the skip reason; rerun it while
  the Mac is idle to get one. Rows no longer see tabs from earlier rows.
