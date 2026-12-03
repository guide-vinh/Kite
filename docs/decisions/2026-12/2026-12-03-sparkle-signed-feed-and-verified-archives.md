# Updates verify the archive before extraction; new feeds are signed, a signed feed is not required yet
- **Date:** 2026-12-03
- **Author:** Peer on SECFIX2 (read-only security review of 2026-12-03, finding F5), under the PO's full authority of
  2026-11-24

- **Context:** Sparkle 2.9.1 (DECISIONS N1) checked the update's EdDSA signature but extracted the archive first, and
  read an unsigned appcast: whoever can serve the feed (the release asset, or the fallback raw feed of
  [2026-12-03 update-feed-fallback](2026-12-03-update-feed-fallback.md)) controls its text, release notes link and
  item metadata, though not an update's content. Sparkle 2.9.1 supports `SUVerifyUpdateBeforeExtraction` and signed
  feeds: `sign_update <feed.xml>` embeds `<!-- sparkle-signatures: edSignature … length … -->` after the feed (the
  signature covers the bytes before that block; checked with Sparkle's own `sign_update` on a throwaway key and
  `scripts/ed25519-verify.py`), and `SURequireSignedFeed` makes the app refuse a feed without a valid one.
- **Decision:**
  - `project.yml` Info.plist: `SUVerifyUpdateBeforeExtraction: true` (every release is EdDSA signed by `make dist`).
    `AppTests/UpdatesWiringTests` pins it.
  - `scripts/dist.sh` (real runs): after the appcast item is added, `sign_feed` runs
    `sign_update --account $KITE_SPARKLE_ACCOUNT <appcast.xml>` (the same keychain key as the zip; also the legacy
    feed when a legacy repo is set), then `dist-tool.py feed-signature` extracts the signature and signed bytes and
    `ed25519-verify.py` checks them against project.yml's `KITE_SPARKLE_PUBLIC_KEY`; a mismatch stops the run before
    any commit, tag or release. Dry runs stay unsigned. `dist-tool.py appcast-add` drops an old signature block and
    `sign_update`'s warning comment from the feed it starts from, so each published feed has exactly one, new
    signature. Tests: `scripts/test-dist-tool.sh` (feed-signature parsing and refusals, re-adding to a signed feed),
    `scripts/test-dist.sh` (the `sign_update` stub signs feeds for real with an RFC 8032 test key; the published feeds
    verify; a feed signed with another key stops the run with nothing published).
  - `SURequireSignedFeed` stays **off**. The Release build still configures `KITEFallbackFeedURL`, the Kite-releases
    raw feed, which is archived and frozen at 0.1.7 and can never be signed. With the requirement on, a check that
    falls back to it would fail, so the fallback would stop working.
- **Alternatives considered:** Turning `SURequireSignedFeed` on now: breaks the fallback path described above.
  Signing the feed with `generate_appcast`: it rebuilds the whole feed from a folder of archives, replacing
  `dist-tool.py`'s checked item handling. Verifying the feed signature with `sign_update --verify`: needs the private
  key from the keychain again; the public key check is offline and also catches the wrong account.
- **Consequences:** Plan to require signed feeds: (1) ship a release made with this `dist.sh`, so the Kite repo's
  latest `appcast.xml` is signed; (2) once the fallback is no longer needed, empty `KITE_SPARKLE_FALLBACK_FEED_URL` in
  project.yml's Release and add `SURequireSignedFeed: true` in the same release; (3) every later release must come
  from `make dist` (an unsigned or hand-edited feed would make those apps report a failed check). Until then a
  tampered feed can still change what an update check reports, but not install anything that is not EdDSA signed
  with Kite's key, and the archive is now verified before it is unpacked.
