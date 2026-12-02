# Updates come from the Kite repo's own releases; the repo is public under MIT
- **Date:** 2026-12-02
- **Author:** PO decision 2026-12-02 (Kite repo goes public after the history rewrite; MIT license); design by the
  Supervisor; recorded by the FEEDMOVE Peer

- **Context:** Until 0.1.6 the app read `https://raw.githubusercontent.com/guide-vinh/Kite-releases/main/appcast.xml`
  and every release went to the separate public repo guide-vinh/Kite-releases (zip as a GitHub Release, appcast.xml
  pushed to its main), because the source repo was private
  ([n1b](../2026-11/2026-11-11-n1b-sparkle-updater-in-the-app.md)). Once guide-vinh/Kite is public, a second repo is
  no longer needed. Installed copies 0.1.0–0.1.6 keep reading the old feed URL until they update.
- **Decision:**
  - **Feed:** `https://github.com/guide-vinh/Kite/releases/latest/download/appcast.xml` (project.yml's Release
    `KITE_SPARKLE_FEED_URL`). `appcast.xml`, with the full history as before, is an asset of every release, so the
    feed is never committed to the repo. Enclosures point to
    `https://github.com/guide-vinh/Kite/releases/download/v<x.y.z>/Kite-<x.y.z>.zip`. This supersedes the feed and
    releases-repo parts of n1b; its signing, EdDSA key and in-app rules stand.
  - **scripts/dist.sh:** `KITE_RELEASES_REPO=guide-vinh/Kite` in `scripts/dist.conf`. Before the build a real run
    downloads the latest release's `appcast.xml` (`gh release view`, `gh release download`) to `build/dist/feed/`;
    a latest release without it is refused (it would drop every older item). One
    `gh release create v<x.y.z> <zip> appcast.xml --verify-tag --latest` publishes the zip and the feed together.
  - **The release tag names the released source:** the source repo is now the releases repo, so tag `v<x.y.z>` must
    point at the commit that carries that version, not at whatever the remote main is when the release is made
    (`--target main` tagged the remote main before `scripts/release.sh` committed project.yml). A real run (not a
    republish) therefore writes the version and build number into project.yml, commits it as
    `chore(release): Kite <x.y.z> (build <n>)` (project.yml only) on `KITE_RELEASES_BRANCH` (must be checked out),
    makes the annotated tag `v<x.y.z>` on that commit and pushes only the tag to the git remote
    `KITE_RELEASES_REMOTE` (default `origin`, checked to name `KITE_RELEASES_REPO`), then creates the release with
    `--verify-tag`. The branch is not pushed by the script (the user pushes main, as before). `scripts/release.sh`
    commits project.yml only if dist.sh has not (a republish: the tag does not move). If the tag push fails, nothing
    is published and the message gives the undo commands; if `gh release create` fails after the tag push, the
    message gives the command to finish it. The legacy repo's release (bridge) still targets its own main.
    A republish replaces both assets with `gh release upload --clobber`. The run refuses a build whose Info.plist
    `SUFeedURL` is not the feed derived from `KITE_RELEASES_REPO`, so project.yml and dist.conf cannot drift.
  - **Bridge release:** while `KITE_LEGACY_RELEASES_REPO=guide-vinh/Kite-releases` is set in dist.conf, the release is
    also published the old way there (zip release + its own appcast.xml, enclosure in that repo, pushed to its
    main), after the Kite repo release. Old copies find the bridge release through the old feed; once installed, it
    reads the new feed. If the Kite repo has no release yet, the new feed starts from the legacy feed, so the full
    history carries over (old items keep their Kite-releases zip URLs, which stay valid). `scripts/release.sh` reads
    the latest version from both repos while the legacy repo is set and names it in the confirmation.
  - **After the bridge:** remove the two `KITE_LEGACY_RELEASES_*` lines from dist.conf. Archive guide-vinh/Kite-releases
    (read-only), never delete it: copies that have not updated yet still read its appcast.xml and download its zips.
  - **Team id out of the tree:** the Apple Developer ID team id is no longer committed. `scripts/dist.conf` holds the
    placeholder `KITE_TEAM_ID=YOURTEAMID`; `scripts/dist.sh` (so `make verify-sign`, `make notarize`, `make dist`,
    `make release`) takes the real id from the environment variable `KITE_TEAM_ID` if set, else from the git-ignored
    `scripts/dist.local.conf` (`KITE_TEAM_ID=<id>`), and refuses the placeholder with a message naming both. The PO's
    main checkout got that local file with the id from the old dist.conf. The id stays in the git history until the
    history rewrite.
  - **Order:** the repo must be public before the bridge release. A private repo's release assets cannot be
    downloaded anonymously, so the new feed only works once it is public.
  - **Public front page and license:** README.md takes over the Kite-releases README (screenshots in `docs/images/`),
    with download links to this repo's Releases, "Build from source", "Contributing" (CLAUDE.md) and "License". The
    old README's performance table moved to `docs/performance.md`. `LICENSE` is the MIT License,
    `Copyright (c) 2026 Vinh Tran`; `THIRD-PARTY-NOTICES.md` copies the licenses of SwiftTerm, Sparkle (with its
    external licenses) and the Unicode Character Database (the width table is generated from it) verbatim.
- **Alternatives considered:**
  - Commit appcast.xml to the Kite repo's main and read it from raw.githubusercontent.com: rejected, every release
    would push a commit to the source repo's main, and the feed would depend on branch state rather than on the
    published release.
  - Keep guide-vinh/Kite-releases for good: rejected by the PO; a second repo is no longer needed once the source is
    public.
  - Switch the feed with no bridge release: rejected, installed copies would never see another update.
  - Keep both feeds forever: rejected, double publishing for every release; one bridge release moves every copy that
    updates.
- **Consequences:**
  - CLAUDE.md §6 needs no change: its Sparkle exception names "the release feed and the update download" without a
    repo. The update check now reaches github.com, which redirects asset downloads to GitHub's asset host.
  - A copy that skips the bridge release (never updates while it is current) still reads the old feed; it sees the
    bridge release there as long as Kite-releases stays archived, not deleted.
  - `make release` (`DRY_RUN=1` shows both publish plans while the bridge is configured) needs `gh` signed in with
    write access to both repos for the bridge release.
  - Tests: `scripts/test-dist.sh` (fake GitHub in the gh stub: assets, latest, bridge and non-bridge runs, feed URL
    check) and `scripts/test-release.sh` (legacy tags, confirmation), in `make test-dist-scripts`.
