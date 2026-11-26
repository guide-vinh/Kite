"""Decision records: print the index, or check the layout (docs/decisions/README.md, ADR 2026-11-26).

Layout: one file per decision at docs/decisions/YYYY-MM/YYYY-MM-DD-<slug>.md, whose first lines are `# <Title>` and
`- **Date:** YYYY-MM-DD`. The numbered ADRs docs/decisions/NNNN-<slug>.md stay where they are. docs/DECISIONS.md is
a static pointer page and holds no `## YYYY-` entry.

Usage:
  python3 -I scripts/decisions.py index [<repo>]   one line per decision, newest first: date, title, path
  python3 -I scripts/decisions.py check [<repo>]   exit status 1 and one line per problem if the layout is broken

<repo> defaults to the current directory. Paths in the output are relative to it.
"""

import os
import re
import sys

DATED_NAME = re.compile(r"^(\d{4}-\d{2})-\d{2}-[a-z0-9]+(?:-[a-z0-9]+)*\.md$")
MONTH_DIR = re.compile(r"^\d{4}-\d{2}$")
NUMBERED_NAME = re.compile(r"^\d{4}-[a-z0-9]+(?:-[a-z0-9]+)*\.md$")
DATE_LINE = re.compile(r"^- (?:\*\*Date:\*\*|Date:) (\d{4}-\d{2}-\d{2})")
LOG_ENTRY = re.compile(r"^## \d{4}-", re.MULTILINE)
OTHER_FILES = {"README.md", "template.md", "0000-template.md"}
HEADER_LINES = 12


def visible(folder):
    return sorted(n for n in os.listdir(folder) if not n.startswith("."))


def read_head(path):
    with open(path, encoding="utf-8") as f:
        return [f.readline().rstrip("\n") for _ in range(HEADER_LINES)]


def title_and_date(path):
    lines = read_head(path)
    title = lines[0][2:] if lines[0].startswith("# ") else None
    date = next((m[1] for m in map(DATE_LINE.match, lines) if m), None)
    return title, date


def records(repo):
    """Yields (relative path, title, date) for every dated and numbered record."""
    base = os.path.join("docs", "decisions")
    for name in visible(os.path.join(repo, base)):
        rel = os.path.join(base, name)
        full = os.path.join(repo, rel)
        if os.path.isdir(full):
            for sub in visible(full):
                if sub.endswith(".md"):
                    yield (os.path.join(rel, sub), *title_and_date(os.path.join(full, sub)))
        elif NUMBERED_NAME.match(name) and name not in OTHER_FILES:
            yield (rel, *title_and_date(full))


def problems(repo):
    base = os.path.join(repo, "docs", "decisions")
    for name in visible(base):
        full = os.path.join(base, name)
        if os.path.isdir(full):
            if not MONTH_DIR.match(name):
                yield f"docs/decisions/{name}: not a YYYY-MM month folder"
                continue
            for sub in visible(full):
                yield from dated_problems(name, sub, os.path.join(full, sub))
        elif name not in OTHER_FILES and not (NUMBERED_NAME.match(name) and not DATED_NAME.match(name)):
            yield f"docs/decisions/{name}: a dated decision belongs in docs/decisions/YYYY-MM/"
    with open(os.path.join(repo, "docs", "DECISIONS.md"), encoding="utf-8") as f:
        if LOG_ENTRY.search(f.read()):
            yield "docs/DECISIONS.md: has a '## YYYY-' entry; add a file under docs/decisions/YYYY-MM/ instead"


def dated_problems(month, name, path):
    rel = f"docs/decisions/{month}/{name}"
    m = DATED_NAME.match(name)
    if not m:
        yield f"{rel}: name is not YYYY-MM-DD-<kebab-slug>.md"
        return
    if m[1] != month:
        yield f"{rel}: belongs in docs/decisions/{m[1]}/"
    title, date = title_and_date(path)
    if not title:
        yield f"{rel}: first line is not '# <Title>'"
    if date != name[:10]:
        yield f"{rel}: Date line {date or 'missing'} does not match the file name"


def main(argv):
    if len(argv) not in (2, 3) or argv[1] not in ("index", "check"):
        sys.stderr.write(__doc__)
        return 2
    repo = argv[2] if len(argv) == 3 else "."
    if argv[1] == "check":
        found = list(problems(repo))
        for line in found:
            print(f"decisions check: {line}", file=sys.stderr)
        return 1 if found else 0
    rows = sorted(records(repo), key=lambda r: (r[2] or "", r[0]), reverse=True)
    for rel, title, date in rows:
        print(f"{date or '----------'}  {title or '(no title)'}  {rel}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
