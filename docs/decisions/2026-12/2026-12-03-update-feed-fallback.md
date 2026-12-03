# The update check falls back to the Kite-releases feed when the Kite repo's feed does not load
- **Date:** 2026-12-03
- **Author:** PO ask 2026-12-03 ("check update link mới failed thì try qua link cũ"); brief FEEDFALLBACK by the
  Supervisor; recorded by the FEEDFALLBACK Peer

- **Context:** [2026-12-02 updates-come-from-the-kite-repo-releases](2026-12-02-updates-come-from-the-kite-repo-releases.md)
  moved the feed to `https://github.com/guide-vinh/Kite/releases/latest/download/appcast.xml`, which answers 404
  while the Kite repo is private. Kite 0.1.7 must be able to ship before the repo goes public, so its update check
  needs a second feed that already works: the bridge release keeps publishing
  `https://raw.githubusercontent.com/guide-vinh/Kite-releases/main/appcast.xml`, which stays readable after that repo
  is archived. The network rule (CLAUDE.md §6, DECISIONS N1) is unchanged: only Sparkle fetches feeds.
- **Decision:**
  - **Configuration:** a new Info.plist key `KITEFallbackFeedURL` from the build setting
    `KITE_SPARKLE_FALLBACK_FEED_URL` (project.yml; empty in Debug, the Kite-releases feed in Release).
    `UpdateFeedConfiguration.fallbackFeedURL` reads it with the feed's rules (https with a host); empty, invalid or
    equal to the feed means no fallback. The fallback is never required: `isComplete` still needs only the feed and
    the key. `UpdateFeedConfiguration.feeds` gives the `UpdateFeedFallback` the updater starts with.
  - **Decision logic (pure):** `App/Models/UpdateFeedFallback.swift` decides which feed a check loads and whether the
    same check runs again; `App/Models/UpdateCheckFailure.swift` reads Sparkle's error by domain and code
    (`SUAppcastParseError`, `SUAppcastError`, `SUDownloadError` = feed did not load; `SUNoUpdateError` = success).
    An error counts as a feed failure only while no appcast has loaded in that attempt, because `SUDownloadError`
    also covers a failed update download. Rules: a check loads the current feed (primary at launch); when it does
    not load and a fallback exists, the same check runs once more with the other feed; if that one also fails its
    error shows and the next check starts with the primary; the feed that loaded stays for the rest of the session
    (memory only, no UserDefaults key).
  - **Sparkle wiring:** `UpdateFeedFallbackDelegate` (`SPUUpdaterDelegate`) returns the current feed from
    `feedURLString(for:)`, records `updater(_:didFinishLoading:)`, and in
    `updater(_:didFinishUpdateCycleFor:error:)` starts the same kind of check again (`checkForUpdates`,
    `checkForUpdatesInBackground`, `checkForUpdateInformation`) when the decision says so. Sparkle 2.9.1 ends the
    session before that callback and explicitly allows a new check from it (`SPUUpdater.m`).
  - **No error alert when the fallback loads:** Sparkle shows the user-initiated check's error through the user
    driver's `showUpdaterError(_:acknowledgement:)` before the cycle ends (`SPUUIBasedUpdateDriver.m`), and the
    standard user driver and its delegate have no hook to drop it. `FeedFallbackUserDriver` implements
    `SPUUserDriver` by forwarding every call to `SPUStandardUserDriver` unchanged, except that an error the delegate
    claims (feed failure that will be retried) is acknowledged at once instead of shown. Sparkle then dismisses its
    "Checking for updates" window, ends the cycle, and the delegate starts the retry, which shows that window again
    and then Sparkle's normal result (update found, up to date, or the retry's own error). Scheduled checks show no
    feed error in Sparkle at all; they retry the same way in the background. Sparkle is not patched.
- **Alternatives considered:**
  - Patch or fork Sparkle to try a list of feeds: rejected, no changes to dependencies; the public user driver and
    delegate protocols are enough.
  - Remember the working feed in UserDefaults: rejected by the brief (session only); after the repo goes public the
    next launch tries the primary first anyway.
  - Probe the primary feed with our own request before Sparkle's check: rejected, only Sparkle may fetch feeds.
  - Use the fallback only for scheduled checks and let a manual check show the 404: rejected, the PO asked for the
    manual check to work silently while the repo is private.
- **Consequences:**
  - While the repo is private, every launch's first check loads the primary (404), then the fallback; the user sees
    the "Checking for updates" window close and open again once on a manual check.
  - Removing the fallback (a later release, after the repo is public and the bridge is over) is: empty
    `KITE_SPARKLE_FALLBACK_FEED_URL` in project.yml's Release; the code then never retries.
  - If a future Sparkle changes the error codes or the order of `showUpdaterError` and the cycle end, the error may
    show before the fallback succeeds; `UpdateFeedFallbackTests` pins the codes Kite expects.
  - Tests: `AppTests/UpdateFeedFallbackTests.swift` (decisions, error reading) and `AppTests/UpdatesWiringTests.swift`
    (configuration, Debug Info.plist has an empty `KITEFallbackFeedURL`).
