# Authority delegated to the Supervisor
- **Date:** 2026-10-29
- **Author:** Not recorded.

- **The user delegated full decision authority to the Supervisor (main session).** Issues are discussed with the Lead,
  then decided, and work continues without waiting for the user.
- **Roles clarified by the user (2026-10-29):**
  - The Supervisor does not code. It hands each step to a Lead and reviews only the final result.
  - The Lead writes the brief, assigns Peers and reviews them until the work is accepted.
  - Peers implement.

  See `docs/slp/README.md`.
- **Note:** the commit-msg hook and the zero-warning gate (this commit) were written by the Supervisor before this
  clarification. They are build infrastructure, verified with positive and negative tests. From step 2 on, all code
  goes through Lead → Peer.
- ADR: [0004](../0004-slp-working-model.md)
