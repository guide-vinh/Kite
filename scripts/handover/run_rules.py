"""H19 to H22: hosted rows, the app code they ran on, the standard list, and a control that failed without the fix."""
import re

from hosted_runs import FAIL, NOT_RUN, PASS, read_runs, standard_rows
from model import Finding, Row, refuse
from repository import APP_PATHSPEC, HARNESS_PATHSPEC

FAILED_LINE = re.compile(r"✘|\bfailed\b|\bFAIL(?:ED)?\b|recorded an issue|\berror:")


class RunRules:
    def __init__(self, repo, commit, handback):
        self.repo, self.commit, self.handback = repo, commit, handback
        self.runs, self.problems = read_runs(repo, handback, "Run")
        self.controls, self.control_problems = read_runs(repo, handback, "Control")
        self.by_alias = {run.alias: run for run in self.runs + self.controls}
        if len(self.by_alias) != len(self.runs + self.controls):
            self.problems.append("two runs have the same name")
        self.last = {name: run for run in self.runs for name in run.rows}  # runs are in order of time

    def has_handed_over_code(self, run):
        return self.repo.same(run.commit, self.commit, APP_PATHSPEC)

    def rows(self):  # H19
        row = Row("; ".join(f"{run.alias} {run.identifier}: {run.counts()}" for run in self.runs))
        row.findings = [Finding("runs", problem) for problem in self.problems]
        if not self.runs and not self.problems:
            return refuse("runs", "no `Run:` line names a hosted run")
        for name, run in self.last.items():
            if run.rows[name] in (FAIL, NOT_RUN):
                row.findings.append(Finding(name, f"{name}: {run.rows[name]} in {run.alias} ({run.identifier})"))
            for earlier in self.runs:
                if run.rows[name] == PASS and earlier.rows.get(name) == FAIL and self._same_check(earlier, run):
                    text = f"{name}: FAIL in {earlier.alias}, PASS in {run.alias}, with the same app and the same steps"
                    row.findings.append(Finding(name, text))
        return row

    def _same_check(self, first, second):
        return self.repo.same(first.commit, second.commit, APP_PATHSPEC + HARNESS_PATHSPEC)

    def app_code(self):  # H20
        if not self.runs:
            return refuse("code", "no readable run")
        row = Row(f"the last run, {self.runs[-1].alias}, has the app code of the handed-over commit")
        if not self.has_handed_over_code(self.runs[-1]):
            row.findings.append(Finding("code", f"the last run, {self.runs[-1].alias}, ran other app code"))
        stale = [name for name, run in self.last.items() if not self.has_handed_over_code(run)]
        if stale:
            row.findings.append(Finding("code", f"ran last on other app code: {', '.join(stale)}"))
        return row

    def standard_list(self):  # H21
        names = standard_rows(self.repo, self.commit)
        if not names:
            return refuse("list", "the standard list cannot be read from idle-window.sh")
        row = Row(f"all {len(names)} rows of the standard list passed on this app code")
        for name in names:
            run = self.last.get(name)
            if not run or not self.has_handed_over_code(run):
                row.findings.append(Finding(name, f"{name}: not run on this app code"))
            elif run.rows[name] != PASS:
                row.findings.append(Finding(name, f"{name}: {run.rows[name]}"))
        return row

    def control(self, references):  # H22
        if not self.handback.answer("H22"):
            return refuse("control", "no answer: name the check and the run or log in which it failed without the fix")
        row = Row("failed without the fix: ", [Finding("control", problem) for problem in self.control_problems])
        named = references.split(self.handback.answer("H22"))
        if not named:
            return refuse("control", "the answer names no run or log, e.g. [control:row] or [control.log:TestName]")
        for target, part in named:
            problem = self._control_problem(references, target, part)
            row.findings += [Finding("control", problem)] if problem else []
            row.note += f"{target}:{part} "
        return row

    def _control_problem(self, references, target, part):
        run = self.by_alias.get(target)
        if run in self.runs:
            return f"{target} is a run with the fix; a control has its own `Control:` line"
        if run:
            return self._hosted_control_problem(run, part)
        path = references.file(target)
        if not path:
            return f"[{target}] does not exist"
        if not part:
            return f"[{target}] names no test; write [{target}:TestName]"
        if not self.repo.run("grep", "-qF", "-e", part, self.commit, "--", "*.swift", "*.sh", "*.py").returncode == 0:
            return f"{part} is no test of the handed-over commit"
        lines = path.read_text(errors="replace").splitlines()
        return None if any(part in line and FAILED_LINE.search(line) for line in lines) \
            else f"{path.name} has no line in which {part} failed"

    def _hosted_control_problem(self, run, name):
        if self.has_handed_over_code(run):
            return f"{run.alias} ran the app code with the fix, so it is no control"
        if run.rows.get(name) != FAIL:
            return f"{name or 'no row'}: {run.rows.get(name, 'not there')} in {run.alias}, a control must FAIL"
        fixed = self.last.get(name)
        return None if fixed and fixed.rows[name] == PASS else f"{name} failed in {run.alias} but passed in no run with the fix"
