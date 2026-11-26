# First release is 0.1.0
- **Date:** 2026-11-14
- **Author:** Not recorded.

- **Decision (user):** the first public release is 0.1.0, not 1.0.0. `make dist VERSION=0.1.0` is accepted: `check-version` now requires the new version to be not lower than `MARKETING_VERSION`, and `write-marketing-version` is a no-op when equal.
- **Reason:** `project.yml` already has 0.1.0 and nothing was released; requiring a strictly greater version would have forced a bump past the user's chosen number. Duplicates stay blocked by `gh release view v<version>` in `dist.sh` and by `appcast-add` refusing a version already in the feed.
