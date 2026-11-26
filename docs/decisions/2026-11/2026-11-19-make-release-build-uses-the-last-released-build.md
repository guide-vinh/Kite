# `make release-build` uses the last released build number (Supervisor)
- **Date:** 2026-11-19
- **Author:** Supervisor

- **`make release-build` builds with project.yml's `CURRENT_PROJECT_VERSION` as is (`build-number.py current`) and
  never writes project.yml; only `make release` (scripts/dist.sh dist) takes the next number and writes it.** Reason:
  release-build used to build with the number + 1 and leave the file unchanged, so the installed 0.1.0 had build 3 and
  the next release, 0.1.1, was published as build 3 too; Sparkle compares `CFBundleVersion`, saw nothing newer and
  offered no update. A local build now always carries the last released number, so every release is newer.
  release-build also reads `PRODUCT_BUNDLE_IDENTIFIER` and `MARKETING_VERSION` with scripts/project-setting.sh (the
  Release value) instead of the first line of the key.
