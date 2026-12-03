# A project icon that fills its avatar is drawn alone, 10 % larger, under one clip
- **Date:** 2026-12-03
- **Author:** Peer RAILCORNER (Supervisor brief, PO full authority 2026-11-24); recorded by the Peer

- **Context:** PO-caught defect in 0.1.7: rail tiles showing the project's own app icon had a light fringe at their
  rounded corners (most visible on an orange icon in dark mode), the initials tiles were clean. `ProjectRailAvatarView`
  drew a `.fill` icon (`ProjectIconFit`) over the white `projectIconPlate`, both clipped to the same rounded square.
  Each layer was anti-aliased on the same edge, so a partly covered edge pixel let the white plate through under the
  partly drawn icon (a conflation fringe, even for a full-bleed square). An icon with its own transparent rounded
  corners showed the plate in them, and one exported on opaque white showed its white corners wherever its corner
  curve did not sit outside the avatar's.
- **Decision:** in `ProjectRailAvatarView.iconFace`, a `.fill` icon is drawn with no plate under it, aspect-filled
  into a square `Layout.projectIconFillOverscan` (0.1) larger than the avatar, centred, and clipped once to the
  avatar's continuous rounded square. The icon's own edge, its rounded corners and any opaque white corners lie
  outside the clip; the only anti-aliased edge is the clip's, a blend of the icon and what is behind the avatar.
  `.inset` icons keep the white plate, the inset and the hairline unchanged. Tested by `ProjectRailIconCornerTests`
  (fixtures in `ProjectIconCornerFixture`).
- **Alternatives considered:** keep the plate but clip plate and icon together once: removes the conflation fringe,
  but the plate still shows white in an icon's own transparent corners. A smaller overscan: 0.04 and 0.08 still let
  white through at 1x for an icon exported on white with corners rounder than the avatar's (radius 0.3 of its side).
  Detecting and cutting an icon's corner background colour: guesswork on icons whose corners match their content.
- **Consequences:** a filling icon loses 5 % of its side on each edge (1.6 pt of the rail's 32 pt avatar). A
  non-square opaque image is centre-cropped instead of shown with plate bars. The few transparent pixels inside a
  filling icon (under 10 % by `Limits.projectIconFillCoverage`) show what is behind the avatar instead of white.
