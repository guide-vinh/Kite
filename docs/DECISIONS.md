# Decisions

This page does not change. Decisions are no longer added here: each one is its own file under `docs/decisions/`, so
parallel branches never edit the same file (ADR
[2026-11-26](decisions/2026-11/2026-11-26-one-file-per-decision-in-month-folders.md)).

## Where decisions live
- **Dated decisions:** `docs/decisions/YYYY-MM/YYYY-MM-DD-<slug>.md`, one per decision, in a folder per month. The
  162 entries this page held until 2026-11-26 were moved there unchanged.
- **Numbered ADRs:** `docs/decisions/NNNN-<slug>.md` (0001–0040, 2026-10-28 to 2026-11-08). They keep their names;
  code and docs refer to them.
- How to write one, and the list of numbered ADRs: [`decisions/README.md`](decisions/README.md).

## Add a decision
1. Copy [`decisions/template.md`](decisions/template.md) to `docs/decisions/<YYYY-MM>/<YYYY-MM-DD>-<slug>.md`. The
   slug is short, ASCII and kebab-case, taken from the title. If the name is taken, add `-2`.
2. Fill the title, `Date`, `Author` and the sections. Commit it with the change it records.

`make test` fails when a file name and its `Date:` line disagree, when a file sits in the wrong month folder, or when
this page gets a `## YYYY-` entry again.

## Find a decision
- Everything, newest first (date, title, path): `make decisions`
- One month: `ls docs/decisions/2026-11/`
- A range of days: `ls docs/decisions/2026-11/2026-11-2*`
- By keyword: `grep -ril sparkle docs/decisions/`
- By author: `grep -l 'Author:.*Supervisor' docs/decisions/*/*.md`
