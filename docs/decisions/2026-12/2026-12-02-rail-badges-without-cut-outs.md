# Rail badges sit over a whole tile, with a thin ring in the rail's colour, instead of cut-outs
- **Date:** 2026-12-02
- **Author:** Supervisor (PO full authority 2026-11-24), from the PO's report on Kite 0.1.5; recorded by the RAILBADGE Peer.

- **Context:** PO report, 2026-12-02, on 0.1.5: the icons now look badly cut. Each badge's ring was
  a hole subtracted from the avatar (`ProjectRailAvatarShape`) and a bump joined to the plate (`ProjectRailPlateShape`),
  per project rail spec §1, kept in ADR 2026-11-16 ux2-visual-fixes (UX2-16: "rail spec cutouts") and in the icon
  ADRs 2026-11-30 project-rail-shows-the-project-icon and 2026-11-30 icon-plate-hairline. Since RAILCENTER (ADR
  2026-12-01 collapsed-rail-centred) the tiles grow up to 1.25x. In the PO's screenshot the holes are at the grown
  size and place while the discs are drawn at the design size, 4 pt further in (the badge layer laid out on the
  design 32 pt avatar inside the 40 pt one): every badged corner shows a bite with no badge in it, the selected plate's
  edge has a notch, and a tile with badges at both right corners (the "P" icon on its white plate) loses both rounded
  corners, so its right edge reads as cut straight. Hosted captures did not reproduce the size mismatch (they draw
  holes and discs at the same scale), but holes can only ever show as bites when anything moves them off their disc.
- **Decision:** No cut-outs. The avatar (initials, opaque icon, transparent icon on its plate) and the hover/current
  plate are always whole continuous rounded squares (`RoundedRectangle`; `ProjectRailAvatarShape` and
  `ProjectRailPlateShape` are deleted). Each badge is drawn over the avatar's corner on a circle in the rail's colour
  (`ShellBackground`) that is `Layout.projectRailBadgeSeparatorWidth` (1 pt) wider on each side than the disc: the
  macOS badge look. `ProjectRailBadge.footprint(inAvatarOf:scale:)` (disc plus ring) replaces `cutout`. The tile passes
  its own scale to `ProjectRailBadgesView`, so the badges are laid out on exactly the avatar under them. Tile size is
  unchanged: with the 1 pt ring every badge stays inside the rail and out of the gaps' middle lines at every text size
  (`ProjectRailCentringTests`). The expanded rail, the switcher, recents and the hint card never cut their avatars
  and are unchanged.
- **Alternatives considered:** keeping the holes and fixing only the scale (rejected: the PO asked for whole tiles,
  and a hole shows the glass, not a separator, whenever disc and hole drift apart); a 2 pt ring (rejected: the top
  tile's agent disc then reaches the middle of the gap under the Coordinator at Medium); shrinking the tiles
  (not needed with the 1 pt ring).
- **Consequences:** Supersedes the badge cut-outs of rail spec §1 and of ADR 2026-11-16 ux2-visual-fixes (UX2-16),
  and the "badge cut-outs" clauses of ADR 2026-11-30 project-rail-shows-the-project-icon and 2026-11-30
  icon-plate-hairline (the plate hairline now follows the plain rounded square). On a hover/current plate the ring
  is the rail's colour, not the plate's. `ProjectRailWholeTileTests` checks on captures, at every text size, light
  and dark, that the avatar shows its fill just outside every badge ring and that the current plate has no bump.
