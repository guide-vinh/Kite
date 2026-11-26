# Working model: Supervisor–Lead–Peer
- **Date:** 2026-10-28
- **Author:** Not recorded.

- **The `slp-rules` plugin only injects rules; the roles are run with Claude Code subagents.** The main session is
  Supervisor + Lead: it writes briefs, reviews, re-runs build/test as evidence, accepts and commits.
- **A new Peer subagent implements each step.** Handoff happens only through `docs/slp/`.
- Reason: user's choice, to save tokens; no Peer needs the chat history. See `docs/slp/README.md`.
- ADR: [0004](../0004-slp-working-model.md)
