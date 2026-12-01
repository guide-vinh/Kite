# The collapsed rail is as wide as the traffic lights need, its tiles grow and stay centred
- **Date:** 2026-12-01
- **Author:** Supervisor (PO full authority 2026-11-24), brief RAILCENTER; recorded by the Peer

- **Context:** PO report on 0.1.4: in the collapsed rail the icons are small and there is a wide empty strip on their
  right. The rail was 52 pt (scaled), but with the sidebar hidden the panel after it moves clear of the traffic lights
  (`SidebarHiddenMainLayout`, panel at 84 pt), so the rail as seen ran from the window edge to 76 pt (before the 8 pt
  gutter) with its tiles centred in the first 52 pt: margins 10 / 34 pt at Medium (9 / 38 Small, 13 / 21 Extra Large).
  This changes the 52 pt collapsed rail of the project rail spec §1 and ADR 2026-11-03 user-decisions-project-rail.
- **Decision:** the collapsed rail is `Layout.projectRailCollapsedWidth(at:)` = max(scaled 52 pt,
  `projectRailCollapsedMinimumWidth` = zoom button's edge 72 + `windowButtonsPanelGap` 12 − `panelGutter` 8 = 76 pt),
  in both sidebar states. The tile is drawn at `Layout.projectRailTileScale(at:)`: the text size's scale grown by
  rail width / scaled 52, capped at `projectRailTileMaximumGrowth` 1.25 (avatar 32 → 40 pt at Medium, 36 Small, 46
  Large and Extra Large), with its height and gap grown alike; the tile, the Coordinator, the hairlines and the footer
  stay centred in the rail; the active bar stays at the leading edge; hints, popovers and footer buttons keep the text
  size's scale. `windowMinWidth(at:)` counts from the collapsed width, so the minimum stays 720 pt at Medium (856 pt
  expanded instead of 880).
- **Alternatives considered:** widening the rail only while the sidebar is hidden (tiles would change size on every
  sidebar toggle); centring the 52 pt tiles in the wider space without growing them (the PO also found them small);
  raising the window minimum by 24 pt (744 pt no longer tiles side by side on a 1440 pt screen).
- **Consequences:** with the sidebar shown it now starts 24 pt further right (the traffic lights sit on the glass
  before it, as with the expanded rail), so the main area is 24 pt narrower at a given window width (at the minimum window the terminal has 50 columns at
  Medium instead of 53, 70 instead of 71 at Extra Large; with the sidebar hidden nothing changes). Guarded by
  `ProjectRailCentringTests` (margins within 1 pt at every text size, light and dark; badges inside the rail).
