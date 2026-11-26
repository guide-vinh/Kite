# One file per decision in month folders; DECISIONS.md becomes a static pointer page
- **Date:** 2026-11-26
- **Author:** Supervisor, PO full authority 2026-11-24 (PO's request); split by the ADR-split Peer

- **Context:** The PO: DECISIONS.md keeps growing; organise it by date folders or date-named files so it is easy to filter (DECISIONS.md keeps growing; organise it by date folders or date-named files so it is easy to filter).
  `docs/DECISIONS.md` had 2378 lines and 162 `## YYYY-MM-DD — Title` entries. Every parallel branch appended to its
  end, so almost every merge conflicted on it, three times on 2026-11-26 alone. The numbered ADRs
  `docs/decisions/0001`–`0040` stopped on 2026-11-08; code and docs refer to them by name.
- **Decision:**
  - Each decision is one file, `docs/decisions/YYYY-MM/YYYY-MM-DD-<slug>.md`: a `# <Title>` heading, a
    `- **Date:**` line, a `- **Author:**` line, then the body. The slug is short, ASCII and kebab-case, from the
    title; a taken name gets `-2`. New ones are copied from `docs/decisions/template.md`.
  - The 162 entries were moved by a one-off script. Each body is unchanged apart from two things: `###` headings
    became `##`, and relative links were rewritten for the new folder depth. A reverse check rebuilt all 162 entries
    from the files and matched the original text. Author is the entry's `Who:` line, else the role named in the
    title's parentheses, else "User/Lead (per the title)" for titles like "User decision: …", else "Not recorded.".
  - The numbered ADRs keep their names and stay indexed in `docs/decisions/README.md`. Their 53 links to
    `../DECISIONS.md#<anchor>` now point to the moved files.
  - `docs/DECISIONS.md` is a static pointer page: where decisions live, how to add and find one.
  - `make decisions` (`scripts/decisions.py index`) prints every record, dated and numbered, newest first: date,
    title, path. It is generated on demand and never committed.
  - `make test` runs `scripts/test-decisions.sh`. It fails when a file name and its `Date:` line disagree, when a file
    sits in the wrong month folder or outside one, or when `docs/DECISIONS.md` gets a `## YYYY-` entry again.
  - `CLAUDE.md` §9.7, `docs/slp/README.md`, `docs/slp/STATE.md`, `docs/slp/STATUS.md`, the spec (NFR-MAINT-11 and
    the `DECISIONS` definition), the ADR template and `scripts/check-warnings.sh` point to the new layout.
- **Alternatives considered:**
  - Day folders (`2026-11-26/<slug>.md`): rejected. They make many one-file folders, and a bare file name no longer
    carries its date for `grep -l` output.
  - One file per month (`2026-11.md`): rejected. Parallel branches would still append to the same file.
  - Keep DECISIONS.md and add a committed, generated index: rejected. The index itself would conflict on every merge.
  - Renumber everything into `NNNN-` ADRs: rejected. Parallel branches would race for the next number, as 0037 and
    0039 already did.
- **Consequences:** Parallel branches add different files, so merges no longer conflict on decisions. Old links to
  `docs/DECISIONS.md#…` anchors in reports and handoffs no longer land on the entry. The page still exists, and
  `make decisions | grep` or `ls docs/decisions/YYYY-MM/` finds the entry. Briefs and rules files outside the repo
  that say "record in `docs/DECISIONS.md`" must now say "add a file under `docs/decisions/YYYY-MM/`".
