# N1b: Sparkle updater in the app
- **Date:** 2026-11-11
- **Author:** Not recorded.

- **Sparkle 2.9.1 is the second dependency** (user-approved, brief N1): `exactVersion: 2.9.1` in `project.yml` on the
  app target only (no kit uses it), revision `066e75a8…` locked in `scripts/app-package-pins.resolved`, which
  `make verify-pins` checks together with `Packages/TerminalKit/Package.resolved` (a package locked in both must agree;
  an unlocked or moved package fails). Sparkle is never in `Packages/TerminalKit/Package.resolved` (no kit depends
  on it, `CLAUDE.md` §2). Cause, found by the Lead: when the generated project has no
  `project.xcworkspace/xcshareddata/swiftpm/Package.resolved`, Xcode's `-resolvePackageDependencies` writes the
  workspace pins into the first local package's lockfile, TerminalKit's. `make verify-pins` therefore copies the app
  lockfile into the project first, and fails if the resolve still changed TerminalKit's lockfile. Release-config
  bench builds pass `KITE_SPARKLE_FEED_URL=` so a bench run never checks the feed. `make audit` checks the Sparkle tag and OSV like SwiftTerm's. Reason: brief N1b
  requirement 1.
- **The app's one allowed network use is Sparkle's update check: the feed and the update download, nothing else**
  (no system profile; Sparkle's default). Reason: user decision, brief N1; `CLAUDE.md` §2 and §6 name it.
- **`SUFeedURL` and `SUPublicEDKey` come from the build settings `KITE_SPARKLE_FEED_URL` / `KITE_SPARKLE_PUBLIC_KEY`**
  (target settings in `project.yml`). The feed is set for Release only; Debug, tests, renders and previews leave it
  empty. The key is empty until the user pastes the public key of Sparkle's `generate_keys` into
  `KITE_SPARKLE_PUBLIC_KEY`. The real updater (`SparkleUpdateChecker`) starts only outside tests and only when both
  are set (`AppEnvironment+Updates`); otherwise there is none, Check for Updates… is disabled and Settings says updates
  are off in this build. Sparkle is never started without a feed, so it never shows its own error dialog at launch.
  Reason: no network in Debug, tests or renders; no Swift literal for the feed.
- **Kite's typed setting `updates.checksAutomatically` (default on) is the single source of truth for automatic
  checks:** written to Sparkle before `start()` and on every change (only when it differs: Sparkle reschedules on each
  write). `SUEnableAutomaticChecks` is `false` in Info.plist only so that Sparkle never shows its own first-launch
  "check automatically?" prompt; the setting then overrides it through Sparkle's defaults. Sparkle's default schedule
  (once a day) is kept; automatic download and install stay off (Sparkle's default), so the update alert always asks.
  Reason: brief N1b requirement 3.
- **No shortcut for Check for Updates…** (no `ShortcutAction`, not in `ShortcutRegistry`): neither preset has one.
  The item sits right after About Kite (`CommandGroup(after: .appInfo)`). Reason: brief N1b requirement 4.
- **No entitlement added.** Sparkle.framework is embedded and signed by Xcode like the app (ad hoc in `project.yml`),
  hardened runtime on; an unsandboxed app needs none of Sparkle's XPC services. Reason: brief N1b requirement 5.
