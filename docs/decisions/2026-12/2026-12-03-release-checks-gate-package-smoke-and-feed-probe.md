# A release needs a passing gate record, passes package and smoke checks before publishing, and is probed after
- **Date:** 2026-12-03
- **Author:** Supervisor (PO full authority 2026-11-24; PO: test stage before release), brief RELCHECK from the Fable
  advisor review of 2026-12-03; recorded by the RELCHECK Peer

- **Context:** Kite 0.1.7 shipped a zip that broke its own signature after a plain `unzip` (ADR
  2026-12-03-release-zip-without-appledouble-and-dmg). Nothing in `make release` exercised the download the way a user
  or Sparkle gets it, nothing tied the released commit to a gate run, and the archived Kite-releases repo was still
  configured as a bridge target. The gate now runs locally (ADR 2026-12-03-the-gate-runs-locally) and leaves a record
  `build/gate-results/<sha>.txt`.
- **Decision:** everything runs inside `make release` / `make dist`; any failure stops the release, no manual step.
  1. `scripts/dist.conf` drops `KITE_LEGACY_RELEASES_REPO/BRANCH` (Kite-releases is archived at 0.1.7; that app has the
     feed fallback). A real `dist.sh` run refuses a configured legacy repo that is archived (`gh repo view --json
     isArchived`). dist.conf keeps `KITE_LEGACY_FEED_URL` / `KITE_LEGACY_FEED_VERSION` for the probe only.
  2. Gate binding: `scripts/gate-record.sh` finds a passing record (`sha:` line and `exit: 0`) for HEAD, or for an
     ancestor (up to 20) when `git diff --name-only <gated>..HEAD` is exactly `project.yml` and every changed line is
     a `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` line (dist.sh's release commit). `release.sh` requires it in
     its Checks step before building; a dry run only warns.
  3. Package (`scripts/release-checks.sh package`, after the appcast item, before the release commit, tag and gh):
     quarantined copy of the zip extracted with ditto (the quarantine must reach the app) and
     `syspolicy_check distribution`; quarantined copy of the DMG, `spctl -a -t open --context
     context:primary-signature`, attached read-only, its app verified, same version/build, `syspolicy_check`;
     `vtool -show-build` minos (or LC_VERSION_MIN_MACOSX) <= 14.0 on every Mach-O; CFBundleShortVersionString and
     CFBundleVersion equal the release and the appcast item's `sparkle:version`; Team ID and `SUPublicEDKey` equal
     those of the previous release's app, which a real run downloads (zip asset of the latest release) into
     `build/dist/previous/`. Dry runs skip only syspolicy_check and spctl (not notarized).
  4. Smoke launch (`scripts/smoke-launch.sh`): the app of the final zip, opened with `open -n -F` and
     `--env HOME/CFFIXED_USER_HOME/TMPDIR` pointing at a throwaway folder, for 15 s: alive, an on-screen layer-0 window
     of its PID (CGWindowListCopyWindowInfo via osascript, no permission needed), no new crash report, no dyld error
     in its output or `log show` for its PID. Only that PID is quit.
  5. Post-publish probe (`scripts/feed-probe.sh`, run by `release.sh` after a real dist): the built app's SUFeedURL
     answers 200 and its highest-build item is the new version/build (retried while the redirect lags); the enclosure
     answers 200 with the feed's length; `sparkle:edSignature` verifies with the previous published app's
     `SUPublicEDKey` (`scripts/ed25519-verify.py`, RFC 8032 in the Python standard library, no keychain); the
     download passes `developer-id.sh check-zip --notarized`; the legacy feed still offers 0.1.7 and its enclosure
     answers 200. A failed probe still commits project.yml (the release is out) and ends with status 1.
  6. `scripts/check-app-sources.py` gains `CatalogCompleteness`: every String Catalog key is translated in vi (and en
     when present), so `make test` (part of the gate the release requires) fails on a missing Vietnamese string.
- **Alternatives considered:**
  - `sign_update --verify` for the signature: it reads the key from the keychain (the PO's private key), which the
    probe must not need; CryptoKit through a Swift script works but compiles on every run; LibreSSL on macOS has no
    Ed25519. The pure-Python verifier is checked against RFC 8032 test 1 and a CryptoKit-made signature.
  - Launching the binary directly for the smoke launch: SwiftUI opens no window for an app that is not activated, so
    the "a window exists" check could never pass; Launch Services (`open -n`) is what users do.
  - Accepting any ancestor's record: a release could then ship code the gate never ran; only bookkeeping lines of
    project.yml may differ.
  - Changing `pre-push-gate.sh` the same way (so pushing main after a release commit needs no new gate run): left for
    the Supervisor; the push guard is a separate policy (ADR 2026-12-03-the-gate-runs-locally).
- **Consequences:** a release takes about 15 s more (smoke) plus the probe's downloads; the smoke launch puts a Kite
  window in front for those seconds. Pixel- and render-dependent checks (render diffs, the rail
  corner pixel assertion, Chat view layout assertions) are deliberately not part of the release flow (PO decision
  2026-12-03: a pixel-exact UI run is slow and not comparable across machines; rendering tests become report-only in
  gate.sh separately). The Chat view robustness fixtures (non-render) stay wanted but are not part of this change:
  the chatview branch is not merged yet. The package checks ran for real on the notarized
  0.1.7 zip and DMG and the smoke launch on a renamed, ad hoc signed copy of 0.1.7; the feed probe has not run against
  the network yet: its first real run is the next `make release`.
