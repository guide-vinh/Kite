# Step 3 GitKit parser accepted
- **Date:** 2026-10-29
- **Author:** Not recorded.

- **Invalid UTF-8 in a path fails the whole status with `parseFailed`.** This is the strict option; revisit if real
  repos hit it.
- **`GitStatus.branch` is optional,** so empty input is a valid, empty status.
- **`GitError.commandFailed(exitCode:)` carries no stderr.** Step 4 decides whether a sanitized summary is safe to show.
- ADR: [0010](../0010-git-cli-integration.md)
