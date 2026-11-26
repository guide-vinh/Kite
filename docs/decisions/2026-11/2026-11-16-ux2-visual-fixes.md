# UX2 visual fixes (review `docs/slp/reports/UX2-visual-review.md`, report in `docs/slp/reports/UX1-fixes.md` §6)
- **Date:** 2026-11-16
- **Author:** Not recorded.

- **UX2-01, minimum window [Lead, with Q2].** The sidebar gives way first (`SidebarWidthRule`, the same rule for drags
  and window resizes): it keeps the main area at 680 pt (80 terminal columns at the default font) and never goes
  below its own minimum. The minimum window width goes from 640 to 720 pt (half of a 1440 pt screen). Real terminal
  columns at the minimum: Medium 37 → 53, Extra Large 50 → 71. The sidebar's 480 pt maximum is now reached only from a
  1212 pt window.
- **UX2-22.** An unfocused selected row is an opaque chip: `PressedFill` composited on `ChipFill`. In High Contrast
  it is a tinted `SelectionUnfocused` chip. The native unemphasized selection no longer shows through.
- **UX2-23/38/27.** A switch that is off, or disabled, has a neutral track; the accent is kept for on. A switch
  disabled by a parent setting shows off.
- **UX2-35.** The "Kite terminal only" rows are disabled while the engine is SwiftTerm; their values are kept.
- **UX2-24.** The disabled Commit button is a neutral plate. The reason is in its tooltip and, for conflicts or nothing
  staged, on a line under the button.
- **UX2-51/52.** High Contrast gets a visible hover fill and a filled pressed state.
- **UX2-02.** Inactive pills are outlined, and short titles are not padded to the minimum width.
- **UX2-06.** Command History is anchored to the terminal panel, and its width is capped to the panel.
- **UX2-16.** The rail shows only whole tiles, then a "+N" control (it opens the project switcher) that counts every
  other open project. The scroll view and its fade are gone.
- **UX2-15.** One dot glyph per state in the tile and in the rows (a ring on a selected switcher row). The badge
  positions on the avatar corner are unchanged: they are rail spec cutouts, and the hover hint explains them.
- **UX2-31.** Search Everywhere rows are at full contrast; only unavailable actions dim. System menu items (Writing
  Tools, Character Viewer) are not listed. A match with more than one run starting mid-word is dropped
  (`Limits.searchEverywhereMaxMidWordRuns`).
- **UX2-43.** During a merge, the branch popup shows the block reason above the rows (the "Merging" pill colours), and
  the rows dim to 0.4 with no hover.
- **UX2-55.** Go to Line past the end shows "past the end, Return goes to the last line" in `SunText`.
- **Deferred.** UX2-34 (Kite's own find bar is an editor feature). The Low items not done are listed with reasons in
  the report.
- **Harness, not app.** The English `TerminalErrors` strings in VI renders: CoreKit follows the process language, and
  the app ships vi.lproj. The project.yml "Binary file" banner came from the fixture's `.binary` default, now text.
