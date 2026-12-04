# The focused editor pane is marked by an accent line under its tab band
- **Date:** 2026-12-04
- **Author:** SPLIT Lead (design pick from three mockups, PO full authority 2026-11-24 delegated through the Supervisor)

- **Context:** With two editor panes (ADR 2026-12-04 editor-split-panes) the keyboard, ⌘W, Save, Find and Get Info act
  on one of them, so the user must see which. Three mockups were rendered with the snapshot tooling
  (`EditorSplitSnapshotTests`, terminal left and diff right, light English and dark Vietnamese; local evidence
  docs/slp/handoff/work/split/mockups/split-style-{accent,quiet,receded}-{en-light,vi-dark}.png): an accent line under
  the focused pane's band, no mark at all, and the unfocused pane's band receding to the content colour.
- **Decision:** The accent line: `palette.accent`, `Layout.editorPaneFocusMarkHeight` (2 pt) over the band's bottom
  hairline of the focused pane, only while split (`EditorPanesView`). The divider is a `separator` hairline
  (`EditorPaneDivider`). The edge drop highlight is the accent at `Layout.editorEdgeDropHighlightFillOpacity` with a
  2 pt accent border, inset 6 pt, `Layout.Radius.group` (`EditorEdgeDropZones`).
- **Alternatives considered:**
  - No mark: in the mockups nothing tells the panes apart when both show terminals; the caret alone is not enough
    while an agent prints.
  - Receding band: in dark mode the content and band colours are nearly the same, so the cue almost disappears; it
    also changes the band's look, which the chips' contrast checks were tuned for.
  - Dimming the unfocused pane: rejected before rendering, the point is to watch two agents at once (and dimmed text
    fails the layout audit's contrast check).
- **Consequences:** The mark uses existing palette tokens, so it follows every theme in light and dark. The mockup
  knob (`EditorSplitStyle`) was removed after the pick.
