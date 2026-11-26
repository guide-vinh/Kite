# Separate `make notarize`
- **Date:** 2026-11-14
- **Author:** Not recorded.

- **Decision (user asked):** `make notarize [DRY_RUN=1]` (`scripts/dist.sh notarize`) builds, signs, notarizes and staples the current version into `build/notarize/<version>/`, without Sparkle signing, appcast, gh, git or any write to `project.yml`. `dist` and `notarize` share `build_sign_notarize`.
- **Reason:** notarization could only be tried inside a full release; this tests the credentials without publishing.
