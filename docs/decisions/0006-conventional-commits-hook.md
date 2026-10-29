# 0006 — Conventional Commits commit-msg hook
- **Status:** Accepted
- **Date:** 2026-10-29

## Context
- CLAUDE.md §9.6: one commit per completed step, Conventional Commits (`feat(git): ...`, `fix(terminal): ...`).
- The user asked for this to be enforced, not just followed.

## Decision
- **`scripts/git-hooks/commit-msg`** checks the first non-comment line of the message against
  `^(feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert)(\([a-z0-9._-]+\))?!?: [^ ].*`.
- Subjects starting with `Merge `, `fixup! `, `squash! ` or `amend! ` are let through.
- On failure it prints the expected form, the allowed types and the rejected subject to stderr and exits 1.
- **`make hooks`** installs it (`git config core.hooksPath scripts/git-hooks`); **`make generate`** depends on
  `hooks`, so a fresh checkout gets it with the first generate.

## Alternatives considered
None recorded.

## Consequences
### Positive
- Non-conforming subjects are rejected locally at commit time.
- The hook lives in the repo and is versioned with it.
### Negative
- Enforced only where `make hooks`/`make generate` has run; `core.hooksPath` is local git config.
- Only the subject is checked; body and footer are free.
### Follow-ups
- None recorded.

## Evidence
- Written by the Supervisor before the role clarification (see ADR 0004); commit `81d00cc`.
- `docs/slp/README.md`: "the Supervisor commits (Conventional Commits, enforced by the hook)".
- All commits since `81d00cc` in `git log` use a Conventional Commits subject or a `Merge ` subject (e.g.
  `add2942 Merge step 7b (fec4933) into 7c terminal panel`).
- The hook was not run for this ADR (the worktree sandbox refused commands naming the hook path).

## References
- [`../DECISIONS.md#2026-10-29--commit-message-hook`](../DECISIONS.md#2026-10-29--commit-message-hook)
  — "Commit message hook"
- [scripts/git-hooks/commit-msg](../../scripts/git-hooks/commit-msg), [Makefile](../../Makefile) targets `hooks`,
  `generate`
- [CLAUDE.md](../../CLAUDE.md) §9.6; commit `81d00cc`
