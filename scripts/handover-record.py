#!/usr/bin/env python3
"""Finds out whether every commit of a push to main was handed over (ADR 2026-12-09-a-script-judges-the-handover).

Usage: python3 -I scripts/handover-record.py <repository> <commit> [<commit already on the remote's main>]
Goes back from <commit>. Each commit needs one of these, and then its predecessor is looked at:
  on the remote   it is the remote's main or an ancestor of it. The way ends there.
  a record        <build>/handover-results/<sha>.txt (scripts/handover-check.sh) with "sha: <sha>" and "exit: 0". It
                  covers everything after its "base:" line, where the way goes on.
  docs only       it changes nothing but files under docs/ and *.md files at the top level.
  a release       it changes nothing but MARKETING_VERSION and CURRENT_PROJECT_VERSION lines of project.yml (dist.sh).
  a plain merge   git makes the same tree from its parents without a conflict. Every parent is looked at.
<build> is the main checkout's build folder; KITE_GATE_BUILD_DIR overrides it (tests).
Exit status: 0 covered, 1 a commit is not covered (named on stderr), 2 bad arguments.
"""
import os
import re
import subprocess
import sys
from pathlib import Path

RELEASE_FILE = "project.yml"
RELEASE_LINE = re.compile(r"^[-+]\s*(MARKETING_VERSION|CURRENT_PROJECT_VERSION):")
DOCUMENT = re.compile(r"^(docs/.+|[^/]+\.md)$", re.S)


class Pushed:
    def __init__(self, root, remote):
        self.root, self.remote = root, remote
        common = Path(self.git("rev-parse", "--path-format=absolute", "--git-common-dir").strip())
        self.results = Path(os.environ.get("KITE_GATE_BUILD_DIR") or common.parent / "build") / "handover-results"

    def run(self, *arguments):
        return subprocess.run(["git", "-C", self.root, *arguments], capture_output=True, text=True, errors="replace")

    def git(self, *arguments):
        return self.run(*arguments).stdout

    def is_ancestor(self, old, new):
        return self.run("merge-base", "--is-ancestor", old, new).returncode == 0

    def recorded_base(self, sha):
        """The base of the commit's passing record, when it lies before the commit."""
        record = self.results / f"{sha}.txt"
        header = record.read_text(errors="replace").split("\nrows:\n")[0].splitlines() if record.is_file() else []
        if f"sha: {sha}" not in header or "exit: 0" not in header:
            return None
        base = next((line[len("base: "):] for line in header if line.startswith("base: ")), "")
        return base if re.fullmatch(r"[0-9a-f]{40,64}", base) and base != sha and self.is_ancestor(base, sha) else None

    def exemption(self, parent, sha):
        names = [name for name in self.git("diff", "--no-renames", "--name-only", "-z", parent, sha).split("\0") if name]
        if all(DOCUMENT.match(name) for name in names):
            return "docs only"
        if names != [RELEASE_FILE]:
            return None
        diff = self.git("diff", "-U0", "--no-color", "--no-ext-diff", parent, sha, "--", RELEASE_FILE).splitlines()
        lines = [line for line in diff if re.match(r"[-+](?!\+\+ |-- )", line)]
        return "a release" if lines and all(RELEASE_LINE.match(line) for line in lines) else None

    def is_plain_merge(self, parents, sha):
        if len(parents) != 2:
            return False
        merged = self.run("merge-tree", "--write-tree", *parents)
        return merged.returncode == 0 and merged.stdout.split()[0] == self.git("rev-parse", f"{sha}^{{tree}}").strip()

    def step(self, sha):
        """(why the commit is covered, commits to look at next), or (None, []) when it is not."""
        if self.remote and self.is_ancestor(sha, self.remote):
            return "on the remote", []
        base = self.recorded_base(sha)
        if base:
            return "handover record", [base]
        parents = self.git("rev-list", "--parents", "-n", "1", sha).split()[1:]
        if len(parents) == 1:
            reason = self.exemption(parents[0], sha)
            return reason, parents if reason else []
        return ("a plain merge", parents) if self.is_plain_merge(parents, sha) else (None, [])


def main(arguments):
    if len(arguments) not in (2, 3):
        print(__doc__, file=sys.stderr)
        return 2
    root, tip, remote = arguments[0], arguments[1], (arguments + [""])[2]
    pushed = Pushed(root, remote)
    if pushed.run("cat-file", "-e", f"{tip}^{{commit}}").returncode != 0:
        print(f"handover-record: {tip} is not a commit", file=sys.stderr)
        return 2
    waiting, seen, reasons = [pushed.git("rev-parse", f"{tip}^{{commit}}").strip()], set(), []
    while waiting:
        sha = waiting.pop()
        if sha in seen:
            continue
        seen.add(sha)
        reason, before = pushed.step(sha)
        if not reason:
            subject = pushed.git("show", "-s", "--format=%s", sha).strip()
            print(f"handover-record: {sha[:12]} ({subject}) has no passing handover record", file=sys.stderr)
            return 1
        reasons.append(f"{sha[:12]} {reason}")
        waiting += before
    print("handover-record: " + "; ".join(reasons))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
