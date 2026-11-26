# Scope of the Supervisor's full authority: deletion and release need the PO (Supervisor; PO via the coordinator)
- **Date:** 2026-11-25
- **Author:** Supervisor; PO via the coordinator

- *Context:* On 2026-11-24 the PO gave the Kite Supervisor full authority, with each decision logged here. On 2026-11-25 the PO confirmed the scope through the coordinator session (agent tổng): everything is the Supervisor's call **except** (1) deleting anything (files, branches, worktrees, apps, data) and (2) release (notarize, publish). Push stays the Supervisor's own call.
- *Decision:*
  - Deletions and releases go to the PO first, either directly or through the coordinator. This covers the post-merge worktree and branch removal in CLAUDE.md §9.9: merged worktrees stay on disk until the PO approves their removal, one batch at a time. A standing approval for post-merge cleanup is requested.
  - Agents may still remove what they themselves created in the session scratchpad or in their own `build/` output, because a test or render run cannot work without that. They never delete branches, worktrees, apps or user data.
  - The Supervisor pushes `main` after a clean gate plus the credential and `.pen` scans, as before.
- *Alternatives considered:*
  - Keep cleaning worktrees after every merge, per §9.9. Rejected: the PO narrowed the authority.
  - Ban agents from deleting even their own temporary files. Rejected: test and render runs could not run. This reading is reported to the PO for confirmation.
- *Consequences:*
  - Merged worktrees pile up on disk between approvals, so free space is checked at each milestone.
  - Release steps (`make install` excluded; notarize and publish) wait for the PO.
