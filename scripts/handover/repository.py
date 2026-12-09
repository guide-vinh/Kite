"""Git questions of the handover check: what one commit adds to its base. Reads only, except for a temporary worktree."""
import functools
import os
import re
import shutil
import subprocess
from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path

APP_CODE = re.compile(r"^(App/|Packages/[^/]+/Sources/|project\.yml$)")
UI_CODE = re.compile(r"^(App/|Packages/(EditorKit|TerminalKit)/Sources/)")
TEST_CODE = re.compile(r"^(AppTests/|Packages/[^/]+/Tests/)")
APP_PATHSPEC = ("App", ":(glob)Packages/*/Sources/**", "project.yml")
HARNESS_PATHSPEC = ("scripts/live-check", ":(exclude)scripts/live-check/audit3/hosted-steps.txt")


@dataclass(frozen=True)
class Change:
    status: str  # A, M, D, R, T
    old: str
    path: str
    edited: bool  # False for a pure move

    @property
    def exists(self):
        return self.status != "D"


class Repository:
    def __init__(self, folder):
        self.folder = folder
        common = self.git("rev-parse", "--path-format=absolute", "--git-common-dir").strip()
        self.main = Path(common).parent
        self.build = Path(os.environ.get("KITE_GATE_BUILD_DIR") or self.main / "build")

    def run(self, *arguments):
        return subprocess.run(["git", "-C", str(self.folder), *arguments], capture_output=True)

    def git(self, *arguments):
        result = self.run(*arguments)
        if result.returncode != 0:
            raise RuntimeError(f"git {arguments[0]}: {result.stderr.decode(errors='replace').strip()}")
        return result.stdout.decode(errors="replace")

    def commit(self, ref):
        result = self.run("rev-parse", "--verify", "--quiet", "--end-of-options", f"{ref}^{{commit}}")
        return result.stdout.decode().strip() if result.returncode == 0 else None

    def is_ancestor(self, old, new):
        return self.run("merge-base", "--is-ancestor", old, new).returncode == 0

    def same(self, first, second, pathspec):
        """Whether two commits hold the same files under the pathspec. An error is an error, not a difference."""
        status = self.run("diff", "--quiet", first, second, "--", *pathspec).returncode
        if status > 1:
            raise RuntimeError(f"git diff {first[:10]} {second[:10]} failed")
        return status == 0

    @functools.lru_cache(maxsize=None)
    def text(self, commit, path):
        """The file's text at the commit; None when it is not there."""
        result = self.run("cat-file", "blob", f"{commit}:{path}")
        return result.stdout.decode(errors="replace") if result.returncode == 0 else None

    def has(self, commit, path):
        return self.run("cat-file", "-e", f"{commit}:{path}").returncode == 0

    def files(self, commit, suffix):
        names = self.git("ls-tree", "-r", "-z", "--name-only", commit).split("\0")
        return [name for name in names if name.endswith(suffix)]

    def changes(self, base, commit):
        fields = self.git("-c", "diff.renameLimit=0", "diff", "-M", "-z", "--name-status", base, commit).split("\0")
        found, index = [], 0
        while index < len(fields) and fields[index]:
            status = fields[index]
            moved = status[0] in "RC"
            old, path = fields[index + 1], fields[index + (2 if moved else 1)]
            found.append(Change(status[0], old, path, status != "R100"))
            index += 3 if moved else 2
        return found

    def added_lines(self, base, commit, change):
        """Line numbers at the commit that the change adds or rewrites."""
        if change.status == "A":
            return set(range(1, len((self.text(commit, change.path) or "").splitlines()) + 1))
        diff = self.git("diff", "-U0", "--no-color", "--no-ext-diff", f"{base}:{change.old}", f"{commit}:{change.path}")
        lines = set()
        for start, count in re.findall(r"^@@ -\S+ \+(\d+)(?:,(\d+))? @@", diff, re.M):
            lines.update(range(int(start), int(start) + int(count or 1)))
        return lines

    def worktrees_at(self, commit):
        """Checkouts whose HEAD is the commit."""
        found, folder = [], None
        for field in self.git("worktree", "list", "--porcelain", "-z").split("\0"):
            if field.startswith("worktree "):
                folder = field[len("worktree "):]
            elif field == f"HEAD {commit}":
                found.append(Path(folder))
        return [path for path in found if path.is_dir() and self.build not in path.parents]

    @contextmanager
    def checkout(self, commit):
        """A clean detached worktree of the commit, removed afterwards (as scripts/gate-local.sh does)."""
        folder = self.build / "handover-check" / f"{commit}-{os.getpid()}"
        folder.parent.mkdir(parents=True, exist_ok=True)
        self.git("worktree", "add", "--detach", "--quiet", str(folder), commit)
        try:
            yield folder
        finally:
            if self.run("worktree", "remove", "--force", str(folder)).returncode != 0:
                shutil.rmtree(folder, ignore_errors=True)
                self.run("worktree", "prune")
