"""Rows of live-pointer runs, read from each part's results.txt, never from the job's colour or the hand-back."""
import json
import re
import subprocess
from pathlib import Path

PASS, FAIL, NOT_RUN, PERSON = "PASS", "FAIL", "NOT RUN", "PERSON"
STATUSES = {PASS: PASS, FAIL: FAIL, NOT_RUN: NOT_RUN, PERSON: PERSON, "QUEUED": NOT_RUN}
STEP_LIST = "scripts/live-check/audit3/hosted-steps.txt"
STANDARD_LIST = "scripts/live-check/idle-window.sh"
SCRIPTED = "A3.script"
RUN_LINE = re.compile(r"^(\S+)\s+(\d{6,})\b")


class RunError(Exception):
    """A run that cannot be read. It is never counted as passed."""


def standard_rows(repo, commit):
    """The checks of the standard list, as idle-window.sh of the commit names them."""
    script = repo.text(commit, STANDARD_LIST) or ""
    return [name for value in re.findall(r'^PART\d="([^"]*)"', script, re.M) for name in value.split()]


def read_results(path):
    """Check id -> result of one results.txt. A check listed twice keeps its worst result."""
    rows = {}
    for line in path.read_text(errors="replace").splitlines():
        fields = line.split(" | ")
        if len(fields) >= 3 and fields[0] in STATUSES:
            result = STATUSES[fields[0]]
            rows[fields[1]] = result if rows.get(fields[1], PASS) == PASS else rows[fields[1]]
    return rows


class HostedRun:
    def __init__(self, repo, alias, identifier):
        self.repo, self.alias, self.identifier = repo, alias, identifier
        details = self._details()
        self.commit, self.created = details["headSha"], details["createdAt"]
        if not repo.commit(self.commit):
            repo.run("fetch", "--quiet", "--no-tags", "origin", self.commit)
        if not repo.commit(self.commit):
            raise RunError(f"run {identifier}: its commit {self.commit[:10]} cannot be fetched")
        self.folder = self._evidence()
        self.rows = self._rows()
        if not self.rows:
            raise RunError(f"run {identifier}: no rows")

    def _gh(self, *arguments):
        try:
            return subprocess.run(["gh", "run", *arguments], cwd=self.repo.folder, capture_output=True, text=True)
        except OSError as error:
            raise RunError(f"run {self.identifier}: gh cannot be started ({error.strerror})") from error

    def _details(self):
        """Commit and time of the finished run; kept beside the results, since GitHub forgets runs."""
        cache = self.repo.build / "handover-results" / "runs" / f"{self.identifier}.json"
        if cache.is_file():
            return json.loads(cache.read_text())
        result = self._gh("view", self.identifier, "--json", "headSha,createdAt,status,workflowName")
        if result.returncode != 0:
            raise RunError(f"run {self.identifier}: {result.stderr.strip() or 'gh run view failed'}")
        details = json.loads(result.stdout)
        if details["status"] != "completed":
            raise RunError(f"run {self.identifier}: {details['status']}, not finished")
        cache.parent.mkdir(parents=True, exist_ok=True)
        cache.write_text(result.stdout)
        return details

    def _evidence(self):
        name, hosted = f"live-pointer-{self.identifier}", self.repo.build / "hosted"
        found = [path for path in [hosted / name, *hosted.glob(f"*/{name}")] if path.is_dir()]
        if found:
            return found[0]
        target = hosted / f"handover-{self.identifier}"
        target.mkdir(parents=True, exist_ok=True)
        result = self._gh("download", self.identifier, "--name", name, "--dir", str(target / name))
        if result.returncode != 0 or not (target / name).is_dir():
            raise RunError(f"run {self.identifier}: no evidence: {result.stderr.strip() or 'gh run download failed'}")
        return target / name

    def _requested(self):
        """(part folder or None, check id, row name) of every requested row: from the run's own list, else from its commit."""
        own = self.folder / "requested.txt"
        if own.is_file():
            return [tuple(line.split("\t")) for line in own.read_text().splitlines() if line.count("\t") == 2]
        steps = self.repo.text(self.commit, STEP_LIST)
        if steps is None:
            return [(None, name, name) for name in standard_rows(self.repo, self.commit)]
        lines = [line.strip() for line in steps.splitlines() if line.strip() and not line.startswith("#")]
        names = [re.sub(r"^steps/|\.\w+$", "", line) for line in lines]
        return [(self._part(name), SCRIPTED, name) for name in names]

    def _part(self, name):
        """The folder of a step file: a3-<folder>-<file>, before 2026-12-09 a3-<file>."""
        full = "a3-" + name.replace("/", "-")
        return full if (self.folder / full).is_dir() else "a3-" + name.rsplit("/", 1)[-1]

    def _rows(self):
        parts = {path.parent.name: read_results(path) for path in sorted(self.folder.glob("*/results.txt"))}
        rows, used = {}, set()
        for part, check, name in self._requested():
            holders = [part] if part else [key for key, value in parts.items() if check in value]
            results = [parts[key][check] for key in holders if check in parts.get(key, {})]
            used.update((key, check) for key in holders)
            rows[name] = results[0] if results else NOT_RUN
        for part, results in parts.items():  # rows nobody requested count too
            rows.update({check if check != SCRIPTED else part.removeprefix("a3-"): result
                         for check, result in results.items() if (part, check) not in used})
        return rows

    def file(self, name):
        path = (self.folder / name).resolve()
        return path if path.is_file() and self.folder.resolve() in path.parents else None

    def counts(self):
        return ", ".join(f"{status} {sum(result == status for result in self.rows.values())}"
                         for status in (PASS, FAIL, NOT_RUN))


def read_runs(repo, document, field):
    """(runs by time, problems) of the `Run: <name> <id>` or `Control: <name> <id>` lines."""
    runs, problems = [], []
    for value in document.all(field):
        match = RUN_LINE.match(value)
        if not match:
            problems.append(f"`{field}: {value[:60]}` is not `{field}: <name> <run id>`")
            continue
        try:
            runs.append(HostedRun(repo, match[1], match[2]))
        except (RunError, OSError, ValueError, KeyError) as error:
            problems.append(str(error) or f"run {match[2]} cannot be read")
    return sorted(runs, key=lambda run: run.created), problems
