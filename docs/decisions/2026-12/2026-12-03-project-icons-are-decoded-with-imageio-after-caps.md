# Project icons are decoded with ImageIO after size and pixel caps (accepted risk)
- **Date:** 2026-12-03
- **Author:** Peer on SECFIX2 (read-only security review of 2026-12-03, finding F7), under the PO's full authority of
  2026-11-24

- **Context:** The project rail shows an icon found in the project folder without a click
  ([2026-11-30 project-rail-shows-the-project-icon](2026-11-30-project-rail-shows-the-project-icon.md)): PNG, ICO,
  ICNS and other ImageIO formats, and SVG through AppKit (`FileSystemKit/ProjectIconDecoder`). A folder from an
  untrusted source therefore feeds a file of its choosing to the system image decoders. The review asked to record
  whether that is accepted.
- **Decision:** Accepted, no code change. The exposure is bounded before any decoder runs: only regular files at
  the known icon locations (`ProjectIconLocations`, `ProjectIconLocator`) are read; the file size is checked first
  (`Limits.projectIcons.maxFileSize`, 2 MiB); for raster formats the frame sizes are read from the header and frames
  over `maxPixelCount` (4096 × 4096) are skipped; the chosen frame is decoded as a thumbnail of at most
  `pixelSize × FileSystemLimits.projectIconDecodeHeadroom` pixels with `kCGImageSourceShouldCache: false`; SVG is drawn
  by AppKit, which fetches nothing. ImageIO and AppKit are the same decoders Finder and Quick Look run on the same
  files, and they get Apple's security updates.
- **Alternatives considered:** Decoding in a separate sandboxed XPC process: real isolation, but a new process,
  entitlement and IPC for an avatar, against the "small and fast" non-goals (CLAUDE.md §1). Allowing only PNG with a
  hand-written parser: a new parser is a larger risk than the system's, and ICO/ICNS/SVG icons would disappear.
  Showing icons only after the user opts in per folder: friction on every project for a risk Finder already takes.
- **Consequences:** A decoder bug in ImageIO or AppKit reachable within those caps could be triggered by opening a
  folder; macOS updates are the mitigation. Revisit if Kite ever decodes other untrusted images without a click with
  weaker caps, or if a sandboxed decode helper is added for another reason.
