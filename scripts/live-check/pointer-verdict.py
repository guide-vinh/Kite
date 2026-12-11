#!/usr/bin/env python3
"""pointer-verdict.py <evidence folder> <harness exit>: the rows and the result of one live-pointer run.

ADR 2026-12-09-live-pointer-job-is-red-on-a-failed-row. The evidence folder holds requested.txt (one line per requested
row, written before the first check: part folder, check id, name shown; tab-separated) and <part folder>/results.txt of
each part that ran. Every requested row is printed once with the result its results.txt gives; a requested row without
one is NOT RUN; when idle-window.sh stopped that part, its <part folder>/stopped.txt gives the reason (HARNESSSTUCK).
A FAIL row nobody requested is printed too. The run is red (exit 1) when a row is FAIL or NOT RUN, when
no row was requested, or when the harness itself ended with an error although its rows passed. PERSON rows do not
count. No row is excluded, tolerated or retried. Exit: 0 green, 1 red, 64 wrong arguments.
"""
import re
import sys
from pathlib import Path

PASS, FAIL, NOT_RUN, PERSON = "PASS", "FAIL", "NOT RUN", "PERSON"
# results.txt status -> the result it counts as. QUEUED (focus-safe mode) is a check that never ran.
STATUSES = {PASS: PASS, FAIL: FAIL, NOT_RUN: NOT_RUN, PERSON: PERSON, "QUEUED": NOT_RUN}
SEPARATOR = " | "
DETAIL_LIMIT = 300
HARNESS_EXITS = {2: "stopped", 3: "setup", 4: "network used"}


def read_rows(results):
    """Check id -> (result, detail) of one results.txt, or None when the part left none."""
    if not results.is_file():
        return None
    rows = {}
    for line in results.read_text(errors="replace").splitlines():
        fields = line.split(SEPARATOR)
        if len(fields) >= 4 and fields[0] in STATUSES:
            rows[fields[1]] = (STATUSES[fields[0]], fields[3])
    return rows


def read_stop(stopped):
    """The reason idle-window.sh stopped a part, or None."""
    if not stopped.is_file():
        return None
    reason = " ".join(stopped.read_text(errors="replace").split())
    return f"part stopped: {reason}" if reason else None


def judge(evidence):
    """(result, name, detail) of every requested row, then of every unrequested FAIL row."""
    requested_file = evidence / "requested.txt"
    lines = requested_file.read_text().splitlines() if requested_file.is_file() else []
    requested = [line.split("\t") for line in lines if line]
    parts = {part: read_rows(evidence / part / "results.txt") for part, _, _ in requested}
    judged = []
    for part, check, name in requested:
        rows = parts[part]
        stopped = read_stop(evidence / part / "stopped.txt")
        if rows is None:
            result, detail = NOT_RUN, stopped or "no results.txt"
        else:
            result, detail = rows.pop(check, (NOT_RUN, stopped or "no row in results.txt"))
        judged.append((result, name, detail))
    for rows in parts.values():
        judged += [(result, check, detail) for check, (result, detail) in (rows or {}).items() if result == FAIL]
    return judged


def main(arguments):
    if len(arguments) != 2 or not arguments[1].isdigit():
        print(__doc__.splitlines()[0], file=sys.stderr)
        return 64
    judged, harness = judge(Path(arguments[0])), int(arguments[1])
    for result, name, detail in judged:
        # The summary is public: no home folder by name.
        detail = re.sub(r"/Users/[A-Za-z0-9._-]+", "~", detail)[:DETAIL_LIMIT]
        print(f"{result:<8}  {name:<24}  {detail}")
    counts = {status: sum(row[0] == status for row in judged) for status in (PASS, FAIL, NOT_RUN, PERSON)}
    reasons = [f"{counts[status]} {status}" for status in (FAIL, NOT_RUN) if counts[status]]
    if not judged:
        reasons.append("no requested rows")
    if harness != 0 and (harness != 1 or not counts[FAIL]):
        reasons.append(f"harness exit {harness} ({HARNESS_EXITS.get(harness, 'error outside the rows')})")
    print("rows: " + ", ".join(f"{status} {count}" for status, count in counts.items()))
    print(f"verdict: {'red: ' + ', '.join(reasons) if reasons else 'green'}")
    return 1 if reasons else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
