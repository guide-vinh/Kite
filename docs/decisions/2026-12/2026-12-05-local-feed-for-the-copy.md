# The live-check copy of a Debug build takes an update feed served on 127.0.0.1 and a fixture shell from LSEnvironment
- **Date:** 2026-12-05
- **Author:** Lead (PO full authority 2026-11-24), PLAN-021 track 2 (RELAUNCH); recorded by the Peer

- **Context:** AUTORESUME (ADR 2026-12-03 resume-agent-sessions-after-an-update) was only checked through the copy's
  `updateRelaunch` hook, never through Sparkle's real install and relaunch. Running that path in the live-check copy
  needs a feed with no network (CLAUDE.md §6). Measured 2026-12-05: `UpdateFeedConfiguration` took only `https`
  feeds; Sparkle 2.9.1 refuses `file` URLs itself (`SPUDownloader`: "The download request URL must use http or
  https"); and a Launch Services launch, which is how Sparkle relaunches the app, always sets `SHELL` to the account's
  shell (an `LSEnvironment` `SHELL` arrives as `/bin/zsh`, other `LSEnvironment` variables arrive as written). Without
  the fixture shell the relaunched copy's restored tabs would type `claude --resume` into the person's own shell.
- **Decision:**
  - `UpdateFeedConfiguration(infoDictionary:allowsLoopbackFeed:)` also takes an `http` feed whose host is `127.0.0.1`
    when `allowsLoopbackFeed` is true; `AppEnvironment.allowsLoopbackFeed(bundle:)` is true only in Debug builds and
    only for the live-check copy's bundle id (`LiveCheckHookPolicy.isCopy`), false in Release (compiled out).
  - `LiveCheckShellPolicy` (Debug, copy only): `KITE_LIVE_CHECK_SHELL` in the process environment replaces `SHELL` for
    the composition root (`AppEnvironment.init`). Kite itself never reads it.
  - `LiveCheckScreenPolicy` (Debug, copy only): without `-KiteLiveCheckScreen`, `KITE_LIVE_CHECK_DISPLAY` in the
    environment names the screen, so the copy relaunched by Sparkle still opens on the harness's screen (PO rule: test
    copies on the secondary screen only).
  - The hook gains `checkForUpdates` (the real user-initiated check) and `windowButton` (a button of Sparkle's own
    windows), Debug-only like the rest of `LiveCheckHook`.
  - Harness check AR.sparkle: serves the feed folder with `python3 -I -m http.server` bound to 127.0.0.1 on a free
    port (`LoopbackFeedServer`, stopped by its own PID, request log kept); writes the copy's `SUFeedURL`, a throwaway
    `SUPublicEDKey` (CryptoKit, in memory only; never the release key, never the keychain) and `LSEnvironment`
    `KITE_LIVE_CHECK_SHELL` and `KITE_LIVE_CHECK_DISPLAY`; before anything is installed, launches the copy through Launch Services and refuses to go
    on unless that launch carries the fixture shell.
- **Alternatives considered:** a `file` feed — Sparkle refuses it. A local `https` server — needs a trusted
  certificate in the keychain. A custom `URLProtocol` in the copy — Sparkle builds its own `URLSession`, and it would
  intercept `https` inside the app. Setting `SHELL` with `launchctl setenv` — changes the person's whole session.
- **Consequences:** Release behaviour is unchanged (`https` only, `SHELL` from the environment or the account). The
  copy's loopback sockets exist only during the install; the run's network sample is taken after the check, on a copy
  launched afresh. Sparkle's relaunch passes no harness arguments (no hook), so the relaunched copy is only read; it lands on
  the harness's screen through `KITE_LIVE_CHECK_DISPLAY`, but Launch Services activates it (one focus take per run);
  the cleanup force-quits it when it does not quit.
