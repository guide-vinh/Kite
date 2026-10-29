# 0004 — Supervisor–Lead–Peer working model and handoff files
- **Status:** Accepted
- **Date:** 2026-10-28 (authority 2026-10-29)

## Context
- The project is built by Claude Code sessions. The user wanted to save tokens: no implementer should need the chat
  history.
- The `slp-rules` plugin only injects rules; the roles themselves have to be run with Claude Code subagents.
- CLAUDE.md §9 requires build/test evidence after each step, one commit per step and a report per task.

## Decision
- **Initial model (2026-10-28):** the main session is Supervisor + Lead. It writes briefs, reviews, re-runs
  build/test as evidence, accepts and commits. A **new Peer subagent** implements each step (and each fix round).
- **Authority delegated (2026-10-29):** the user delegated full decision authority to the Supervisor. Issues are
  discussed with the Lead, decided, and work continues without waiting for the user. The user can override.
- **Roles clarified by the user (2026-10-29), chain Human → Supervisor → Lead → Peer:**
  - Supervisor (main session): hands each step to a **new** Lead with a step charter; reviews only the Lead's final
    result (diff, review file, re-runs `make generate && make build && make test`, forbidden-pattern grep); decides,
    commits, updates `STATE.md` and `DECISIONS.md`. Never writes code, briefs or fixes.
  - Lead (a new subagent per step): writes `briefs/NN-<step>.md`, spawns Peers, reviews with commands (never trusts
    the report alone), sends fix rounds to a **new** Peer, writes `reviews/NN-<step>.md`. Does not write feature
    code or commit.
  - Peer (a new subagent per brief / fix round): implements exactly the brief, writes `reports/NN-<step>.md`.
    Does not commit or touch files outside the brief.
  - Peer (Reviewer, final step): reviews the whole Phase 1 diff without being given anyone's conclusions.
- **Handoff only through `docs/slp/`:** `STATE.md` (single handoff file for a new session), `briefs/`,
  `reports/`, `reviews/`, each with a template in `docs/slp/README.md`.
- **Relay fallback:** if a Lead cannot spawn subagents, it stops and says so; the Supervisor spawns each Peer with
  the Lead's brief verbatim and passes the result back. The Lead still owns the step.

## Alternatives considered
- **Main session acts as Supervisor and Lead** — the initial model (2026-10-28); replaced on 2026-10-29 by the
  user's role clarification (Supervisor does not code, a new Lead per step).
- **Relying on the `slp-rules` plugin alone** — not possible: it only injects rules, it does not run roles.

## Consequences
### Positive
- Each agent reads only the files named in its prompt (context budget); a new Supervisor session reads only
  `STATE.md`.
- Every acceptance is backed by commands re-run by someone other than the implementer (Lead, then Supervisor).
- Decisions and open points survive between sessions in versioned files.
### Negative
- More agents and more files per step (brief, report, review, fix rounds).
- `STATE.md` must be kept current by hand; parts of it go stale (see the report for this ADR set).
- The commit-msg hook (ADR 0006) and the zero-warning gate (ADR 0005) were written by the Supervisor **before**
  the role clarification. They are build infrastructure, verified with positive and negative tests; from step 2 on,
  all code goes through Lead → Peer.
### Follow-ups
- Step 8: final review by a Peer Reviewer (`STATE.md` step table).

## Evidence
- `docs/slp/README.md` at `55b072e` has the role "Supervisor + Lead — main Claude session"; at `44f6260` it has
  "Chain of work: Human → Supervisor → Lead → Peer", the authority line and the relay fallback.
- Steps 2–7c each have a brief, report and review under `docs/slp/` (`02-processkit` … `07c-terminal-ui`).

## References
- [`../DECISIONS.md#2026-10-28--working-model-supervisorleadpeer`](../DECISIONS.md#2026-10-28--working-model-supervisorleadpeer)
  — "Working model: Supervisor–Lead–Peer"
- [`../DECISIONS.md#2026-10-29--authority-delegated-to-the-supervisor`](../DECISIONS.md#2026-10-29--authority-delegated-to-the-supervisor)
  — "Authority delegated to the Supervisor"
- [docs/slp/README.md](../slp/README.md), [STATE.md](../slp/STATE.md), [CLAUDE.md](../../CLAUDE.md) §9
- Commits `55b072e`, `44f6260`
