"""What an answer names in square brackets: [run], [run:row], [run:file], [file], [file:text in it], [file:line]."""
from pathlib import Path

from documents import REFERENCE
from hosted_runs import PASS

IMAGES = (".png", ".jpg", ".jpeg", ".gif", ".heic")


class References:
    def __init__(self, repo, commit, work, run_rules):
        self.repo, self.commit, self.work, self.run_rules = repo, commit, Path(work), run_rules

    @staticmethod
    def split(text):
        return [tuple(part.strip() for part in name.partition(":")[::2]) for name in REFERENCE.findall(text)]

    def file(self, name):
        """A file in the task folder or the main checkout that is not empty."""
        candidates = [self.work / name, self.repo.main / name]
        return next((path for path in candidates if path.is_file() and path.stat().st_size > 0), None)

    def problem(self, target, part):
        run = self.run_rules.by_alias.get(target)
        if run:
            return self._run_problem(run, part)
        path = self.file(target)
        text = path.read_text(errors="replace") if path else self.repo.text(self.commit, target)
        if not text:
            return f"[{target}] does not exist"
        if part.isdigit():
            return None if 0 < int(part) <= len(text.splitlines()) else f"{target} has no line {part}"
        return None if part in text else f"{target} does not say \"{part}\""

    def _run_problem(self, run, part):
        if not part or run.file(part):
            return None
        if part not in run.rows:
            return f"run {run.alias} has no row or file {part}"
        if run.rows[part] != PASS:
            return f"{part} is {run.rows[part]} in {run.alias}"
        return None if self.run_rules.has_handed_over_code(run) else f"{run.alias}:{part} ran other app code"

    def problems(self, text):
        return [problem for problem in (self.problem(*name) for name in self.split(text)) if problem]

    def has_image(self, text):
        for target, part in self.split(text):
            run = self.run_rules.by_alias.get(target)
            name = part if run else target
            if name.lower().endswith(IMAGES) and (run.file(name) if run else self.file(name)):
                return True
        return False
