"""H11 to H18 and H23: tests, documents, gate, tree, base, commits, paths and tokens of the handed-over commit."""
import fnmatch
import re

from model import Finding, Row, refuse
from repository import APP_CODE, TEST_CODE
from transcripts import tokens_of

SUBJECT = re.compile(r"^(feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert)(\([a-z0-9._-]+\))?!?: \S")
TRAILERS = {
    "Co-Authored-By": re.compile(r"^Claude .*<noreply@anthropic\.com>$", re.M),
    "Claude-Session": re.compile(r"^https://claude\.ai/code/session_\w+$", re.M),
}
EVERYTHING = {"", ".", "/", "*", "**"}
LISTED = 5


class TaskRules:
    def __init__(self, repo, base, commit, changes, brief, handback):
        self.repo, self.base, self.commit, self.changes = repo, base, commit, changes
        self.brief, self.handback = brief, handback
        self.app = [change.path for change in changes if change.edited and APP_CODE.match(change.path)]

    def _comes_with(self, what, found):
        if not self.app:
            return Row("no app code changed")
        if found:
            return Row(f"{len(found)} changed, e.g. {found[0]}")
        return refuse(what, f"app code changed ({self.app[0]} and {len(self.app) - 1} more) without {what}; add it or a reason")

    def _present(self, pattern):
        return [change.path for change in self.changes if change.exists and change.edited and re.match(pattern, change.path)]

    def tests(self):  # H11
        return self._comes_with("a test", self._present(TEST_CODE))

    def spec(self):  # H12
        return self._comes_with("a spec entry", self._present(r"docs/spec/"))

    def decision(self):  # H13
        new = [change.path for change in self.changes
               if change.status == "A" and re.match(r"docs/decisions/\d{4}-\d\d/.+\.md$", change.path)]
        return self._comes_with("an ADR", new)

    def gate(self):  # H14
        record = self.repo.build / "gate-results" / f"{self.commit}.txt"
        if not record.is_file():
            return refuse("gate", f"no gate record of this commit; run scripts/gate-local.sh {self.commit[:12]}")
        lines = record.read_text(errors="replace").splitlines()
        if f"sha: {self.commit}" not in lines or "exit: 0" not in lines:
            result = next((line for line in lines if line.startswith("exit:")), "no exit line")
            return refuse("gate", f"the gate did not pass on this commit ({result})")
        return Row(f"{record.name}: exit 0")

    def clean_tree(self):  # H15
        folders = self.repo.worktrees_at(self.commit)
        if not folders:
            return refuse("tree", "no worktree has this commit checked out, so nobody can tell what was left uncommitted")
        row = Row(f"{len(folders)} checkout(s) of this commit, untracked files included")
        for folder in folders:
            status = self.repo.git("-C", str(folder), "status", "--porcelain", "-z").split("\0")
            dirty = [entry[3:] for entry in status if entry]
            if dirty:
                row.findings.append(Finding("tree", f"{folder.name}: not committed: {', '.join(dirty[:LISTED])}"))
        return row

    def contains_base(self):  # H16
        if not self.repo.is_ancestor(self.base, self.commit):
            return refuse("base", f"the commit does not contain its base {self.base[:12]}; rebase or merge it in")
        if self.base == self.commit:
            return refuse("base", "the commit is the base itself: nothing is handed over")
        return Row(f"contains {self.base[:12]}")

    def commits(self):  # H17
        row = Row()
        commits = self.repo.git("rev-list", "--no-merges", f"{self.base}..{self.commit}").split()
        for sha in commits:
            subject = self.repo.git("show", "-s", "--format=%s", sha).strip()
            problems = [] if SUBJECT.match(subject) else ["not a Conventional Commit"]
            for name, pattern in TRAILERS.items():
                value = self.repo.git("show", "-s", f"--format=%(trailers:key={name},valueonly)", sha)
                problems += [] if pattern.search(value) else [f"no {name} trailer"]
            if problems:
                row.findings.append(Finding(sha[:8], f"{sha[:8]} {subject[:50]}: {', '.join(problems)}"))
        row.note = f"{len(commits)} commits: subject and trailers"
        return row if commits else refuse("commits", "no commit of its own")

    def paths(self):  # H18
        source, stated = "brief", self.brief.all("Paths")
        if not stated:
            source, stated = "hand-back", self.handback.all("Paths")
        patterns = [pattern.strip("`") for value in stated for pattern in re.split(r"[,\s]+", value) if pattern]
        if not patterns:
            return refuse("paths", "neither the brief nor the hand-back has a `Paths:` line")
        if EVERYTHING.intersection(patterns):
            return refuse("paths", "`Paths:` names the whole repository")
        changed = {path for change in self.changes for path in (change.old, change.path)}
        outside = sorted(path for path in changed if not any(
            path == pattern or path.startswith(pattern.rstrip("/") + "/") or fnmatch.fnmatchcase(path, pattern)
            for pattern in patterns))
        return Row(f"{len(changed)} changed paths against the {source}'s: {' '.join(patterns)}",
                   [Finding(path, f"{path} is outside the stated paths") for path in outside])

    def tokens(self):  # H23
        cap = self.brief.token_cap()
        names = self.handback.all("Transcript")
        if cap is None:
            return refuse("tokens", "the brief names no cap (`hard cap 5M`)")
        if not names:
            return refuse("tokens", "no `Transcript:` line, so the tokens cannot be counted")
        start, total = (self.handback.all("Start") or [""])[0], 0
        for name in names:
            used = tokens_of(name, start)
            if not used:
                return refuse("tokens", f"no usage found for transcript {name}")
            total += used
        text = f"{total / 1e6:.2f}M of {cap / 1e6:g}M, cache included{', counted since ' + start if start else ''}"
        return refuse("tokens", f"over the cap: {text}") if total > cap else Row(text)
