# A project icon's white plate gets a separator hairline
- **Date:** 2026-11-30
- **Author:** Supervisor, PO full authority 2026-11-24 (brief RAILPOLISH); recorded by the RAILPOLISH Peer

- **Context:** VIRAIL (ADR 2026-11-30 project-rail-shows-the-project-icon) insets a transparent project icon on a
  white plate (`ProjectIconFit.inset`, `Layout.projectIconTransparentInset`, `Palette.projectIconPlate`). In light mode
  the plate vanished on the white Recent Projects card and the near-white rail: inset icons looked plateless and
  smaller than the letter tiles beside them (renders railicon-recents / railicon-expanded, small, English, light).
- **Decision:** `ProjectRailAvatarView` draws a hairline of `Palette.separator` (the `Separator` asset colour, light
  and dark) around the plate, inside the avatar's own shape: the caller's corner radius (`Layout.Radius.avatar` in the
  rail) and the badges' cut-outs. Its width is `Layout.projectIconPlateHairlineWidth` (the shared 1 pt hairline). It is
  drawn only where the plate shows: an inset (transparent) icon. Initials tiles and opaque icons, which fill the
  avatar, get none.
- **Alternatives considered:** a grey plate (changes the icon's own colours and the dark-mode legibility VIRAIL chose
  white for); a shadow (blurry at 26–32 pt, and the rail has no other shadows on avatars); a hairline on every icon
  (an opaque icon brings its own edge, and a line on its art reads as a frame).
- **Consequences:** the plate keeps its outline on any light surface; on the dark glass the hairline is barely seen,
  which is fine since the white plate already stands out there. An opaque icon that is white at its edge can still
  blend into a white card: that is the icon's own look.
