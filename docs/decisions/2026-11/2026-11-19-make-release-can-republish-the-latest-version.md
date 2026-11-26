# `make release` can republish the latest version with a higher build (Supervisor, PO request)
- **Date:** 2026-11-19
- **Author:** Supervisor, PO request

- **Entering the latest released version in `make release` republishes it instead of being refused.** It prints
  "v<x.y.z> is already released (build <n>)" and asks `Republish v<x.y.z> (build <n>) as build <m>? [y/N]` (default
  No). The build is project.yml + 1 as always. It must be greater than every build in the feed: release.sh checks the
  local feed, and dist.sh checks the fetched feed before it builds. A version lower than the latest release is now
  refused at the prompt. Reason: 0.1.1 was published as build 3, the same build as the installed 0.1.0, so Sparkle
  offered nothing. 0.1.1 has to ship again as build 4 without a new marketing version.
- **A republish keeps the release and its tag.** `scripts/dist.sh dist <v> --republish` builds, signs, notarizes and
  zips exactly as a release does, then runs `gh release upload v<v> <zip> --clobber` (no `release create`, no tag
  change). It replaces the feed item of that version in place (`dist-tool.py appcast-add --replace`: new
  sparkle:version, length, edSignature and pubDate; the other items are kept) and pushes the feed, then updates the
  release notes. Only the latest version in the feed can be republished. release.sh commits project.yml as
  `chore(release): Kite <v> (build <m>, republish)`. Reason: the download URL in the feed stays the same, and no
  tag is ever rewritten.
