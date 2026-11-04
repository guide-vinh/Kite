# Kite specification

**Spec version:** 1.0 (Phase 1) · **Date:** 2026-10-29

This folder says **what Kite does and must do** at the end of Phase 1. Every requirement has a stable ID, so it can
be traced to how it is checked: an automated test, a measurement, a code review or a manual check.

The spec describes what is **built**. A requirement from `CLAUDE.md` or `PROMPT-phase1.md` that is not built or not
verified is still listed here. The traceability matrix then marks it *Pending* or *Not met*.

## Files

| # | File | Contents |
|---|---|---|
| 1 | [01-product.md](01-product.md) | Vision, target users, goals and non-goals, glossary, Phase 1 scope, roadmap candidates |
| 2 | [02-functional.md](02-functional.md) | Functional requirements `FR-<AREA>-NN` (project, layout, tree, git, terminal, environment, settings, shortcuts, localization, errors) |
| 3 | [03-non-functional.md](03-non-functional.md) | Non-functional requirements `NFR-<AREA>-NN` (performance, security, reliability, accessibility, UI, compatibility, maintainability, testing) |
| 4 | [04-architecture.md](04-architecture.md) | Modules, CoreKit protocols, composition root, sequence diagrams, concurrency, logging, constants |
| 5 | [05-ui-states.md](05-ui-states.md) | Every screen and state, described by behaviour |
| 6 | [06-traceability.md](06-traceability.md) | One row per requirement: ID → verification → status, plus known limitations and what is not met |
| — | [terminal-emulator.md](terminal-emulator.md) | Kite's own terminal emulator (ADR 0031): requirements `TE-*` and test plan; design stage, all Pending |

## How to read it

1. Start with [01-product.md](01-product.md) for scope and vocabulary (see its glossary).
2. Read the requirement areas you need in 02 / 03. Each requirement has the same fields:
   - **ID**: see the scheme below.
   - **Statement**: "Kite shall …".
   - **Rationale**: why it exists.
   - **Acceptance**: concrete criteria that a test or a manual check can confirm.
   - **Source**: `CLAUDE.md §x`, `PROMPT-phase1.md` line or section, `docs/DECISIONS.md` date + heading,
     a file in `docs/slp/reports/` or `docs/slp/reviews/`, or "as built (`<file>`)" for behaviour that the code has
     but no document asks for.
   - **Verification hint**: where the evidence probably lives: a test file and function (found with grep), a
     measurement, a review file, or "manual". The status itself is set only in
     [06-traceability.md](06-traceability.md).
3. Use [04-architecture.md](04-architecture.md) and [05-ui-states.md](05-ui-states.md) for how the requirements are
   built and what the user sees.
4. Use [06-traceability.md](06-traceability.md) to see what is verified.

Code paths are relative to the repository root. Links between spec files are relative.

## Requirement IDs

- Functional: `FR-<AREA>-NN`. Non-functional: `NFR-<AREA>-NN`. `NN` always has two digits (`01`, `02`, …).
- Area codes:
  - Functional: `PRJ`, `LAY`, `TREE`, `GIT`, `TERM`, `ENV`, `SET`, `KEY`, `L10N`, `ERR` (defined in
    [02-functional.md](02-functional.md)).
  - Non-functional: `PERF`, `SEC`, `REL`, `A11Y`, `UI`, `COMP`, `MAINT`, `TEST` (defined in
    [03-non-functional.md](03-non-functional.md)).
- **IDs are never reused or renumbered.** New requirements get the next free number in their area, even if a number
  in between was retired.
- A retired requirement stays in its file, with the heading suffix **"(Retired)"**, the version it was retired in,
  and the reason. Its row stays in the traceability matrix with status *Retired*.

## Statuses (used in 06-traceability.md)

| Status | Meaning |
|---|---|
| **Verified** | Every acceptance criterion is backed by evidence that was run or read: an automated test that asserts it, a recorded measurement within budget, or a code review recorded in a review file. |
| **Partially** | Some acceptance criteria have evidence, others do not; for example, a test covers the logic but the live UI was never checked. The matrix says what is missing. |
| **Pending** | Built (or believed built), but there is no evidence yet. Usually a manual check by the user, or a measurement not yet taken. |
| **Not met** | Not built, or the evidence shows that the requirement is violated. |
| **Retired** | No longer a requirement (see above). |

A status is never rounded up. If it is unclear whether a test covers the whole requirement, the status is
*Partially*.

## Change process

1. Any agent (Supervisor, Lead, Peer) or the user may **propose** a change: a new requirement, a changed criterion,
   a retirement or a status change. The proposal goes in that agent's report or review file, with the reason and
   the evidence.
2. Changes go through the **Supervisor**, who approves or rejects them and records the decision in
   `docs/DECISIONS.md`. Peers never change the spec on their own initiative outside a brief.
3. An approved change bumps the **spec version**: minor (`1.1`) for added, changed or retired requirements and
   status updates; major (`2.0`) for a new phase. The version and date at the top of this file are updated.
4. IDs follow the rules above. A changed requirement keeps its ID. A requirement whose meaning changes completely
   is retired and replaced by a new ID.

## Version history

| Version | Date | Change |
|---|---|---|
| 1.0 (Phase 1) | 2026-10-29 | First version, written from the Phase 1 code, `CLAUDE.md`, `PROMPT-phase1.md`, `docs/DECISIONS.md` and the step reports and reviews. |
