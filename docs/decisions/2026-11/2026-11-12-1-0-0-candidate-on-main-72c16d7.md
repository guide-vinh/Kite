# 1.0.0 candidate on main `7a3d877`
- **Date:** 2026-11-12
- **Author:** Not recorded.

- **Supervisor gate:** `make release` exit 0, clean gate exit 0, 0 restarts. App 2612, TerminalKit 816, TerminalCore 572, EditorKit 435, GitKit 305, FileSystemKit 170, CoreKit 110, ProcessKit 95.
- **Renders:** two full runs, 2085 files each, 0 restarts. run1 vs run2: 2025 of 2025 identical. Against `reference-r43-run1`: 12 new `n1-updates-settings-*` renders, and `p-restore-settings-extraLarge-en-light` re-based (V1a). New reference: `build/evidence/V1/reference-v1-run1`.
- **Version:** no version commit. `make dist VERSION=1.0.0` sets the version and build number at build time and writes them into `project.yml` afterwards. Pasting the Sparkle public key into `project.yml` is a configuration change only; it is checked by `make verify-sign` and the dist run, not by a new gate.
- **Visible defect, not blocking:** in a build without an updater (no key), the "Check for updates automatically" switch looks enabled. 1.0.0 has a key, so this does not show there. Fixed in step 49 with the disabled-row style.
- **Still open for V1:** LC1 live run (needs an unlocked Mac), the user's one-time notarytool and Sparkle key steps, then `make dist VERSION=1.0.0`.
