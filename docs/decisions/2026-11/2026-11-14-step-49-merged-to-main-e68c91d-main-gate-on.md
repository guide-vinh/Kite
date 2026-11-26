# Step 49 merged to main (`5fa90fd`), main gate on `833d752`
- **Date:** 2026-11-14
- **Author:** Not recorded.

- **Gate (clean, main `833d752`):** generate, build, test, lint, verify-pins exit 0, 0 `Restarting after`. Tests: CoreKit 113,
  ProcessKit 95, GitKit 305, FileSystemKit 170, TerminalKit 940 + 670, EditorKit 435, App 2703. The Release build has the
  Sparkle feed and public key (Release only; Debug has neither, `UpdatesWiringTests`).
- **Earlier run, not counted:** the gate before had one red test, `ToolWindowKeyOverCardTests` (searchEverywhere card,
  terminal focus), while test windows were being quit by hand; the suite passed 3 of 3 alone and the full rerun passed.
- **Renders:** two full runs, 0 restarts, 2121 files each; 2120 identical. The one difference,
  `popup-min-quickopen-extraLarge-dark`, is the editor tab strip scrolled one tab short in run1 (run2 matches the
  reference); an editor-area render flake like `e44a-softwrap`, queued with it, not from step 49. Against
  `reference-v1-run1`: 1929 identical, the rest the step 49 expected list (as the Lead's runs). New reference:
  `build/evidence/49main/reference-m49-run2`.
- **Also on main:** first release 0.1.0 (`make dist` accepts the current version), `make notarize`, the Sparkle public key.
- 2026-11-15: `make publish` (scripts/publish.sh; renamed `make release`, see the follow-up below) is the normal release: it prompts for the version, suggests the next patch from the local appcast clone (no network), checks the tree, confirms, runs `dist.sh dist` and commits `project.yml`. Reason: one command, no version typed into a Makefile variable. `make dist` stays for scripted use.
- 2026-11-15 (follow-up): the interactive release is `make release` (scripts/release.sh, tested by scripts/test-release.sh, override variable `KITE_RELEASE_DIST`); there is no `publish` target. The local Release build that `make release` used to be is now `make release-build` (`make install` still reads its `build/release/Kite.app`), and its script test is `make test-release-build-scripts` (scripts/test-release-build-scripts.sh), so the names do not clash. Reason: the user wants the short name for the command they type for a release.
- 2026-11-15: `make release` (scripts/release.sh) reads the latest released version online: the highest `vX.Y.Z` tag of the releases repo (`KITE_RELEASES_REPO`), via read-only `git ls-remote --tags --refs`, 15 s timeout, and suggests the next patch of the higher of that and project.yml; offline it says so and uses the local appcast clone. This is a script on the user's Mac, not the app: the app's no-network rule (section 6) is unchanged. Reason: the local clone was stale or missing on a fresh Mac. Tests use a stub (`KITE_RELEASE_LS_REMOTE`), never the network.
