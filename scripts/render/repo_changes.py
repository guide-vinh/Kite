"""Git access for scripts/render/suites-for-changes.py: changed paths, changed lines, file contents.

Two sources: the worktree (committed + uncommitted + untracked changes since the merge base of `base` and HEAD), or a
revision (`--head REV`: the changes in `base...REV`, contents read from REV).
"""

import fnmatch
import os
import re
import subprocess

GRAPH_PREFIXES = ("App/", "AppTests/")
GRAPH_PATTERNS = ("Packages/*/Sources/*",)
GRAPH_PATHSPEC = ("App", "AppTests", "Packages")
_HUNK = re.compile(r"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@")


class GitError(Exception):
    pass


def in_graph(path):
    return path.endswith(".swift") and (
        path.startswith(GRAPH_PREFIXES) or any(fnmatch.fnmatch(path, p) for p in GRAPH_PATTERNS))


class Hunk:
    def __init__(self, old_start, old_count, new_start, new_count):
        self.old_lines = range(old_start, old_start + old_count)
        self.new_lines = range(new_start, new_start + new_count)
        # A pure deletion sits between new_start and the line after it.
        self.positions = list(self.new_lines) or [max(new_start, 1), new_start + 1]


class Repository:
    def __init__(self, root, base, head):
        self.root, self.head = root, head
        self.merge_base = self.git("merge-base", base, head or "HEAD").strip()

    def git(self, *args, stdin=None):
        result = subprocess.run(["git", "-c", "core.quotePath=false", *args], cwd=self.root, input=stdin,
                                capture_output=True, check=False)
        if result.returncode != 0:
            raise GitError(f"git {' '.join(args)}: {result.stderr.decode(errors='replace').strip()}")
        return result.stdout.decode("utf-8", errors="replace")

    def changed_paths(self):
        if self.head:
            return sorted(set(self._names(f"{self.merge_base}...{self.head}")))
        names = self._names(f"{self.merge_base}...HEAD") + self._names("HEAD")
        return sorted(set(names) | set(self.untracked()))

    def _names(self, *revs):
        return [p for p in self.git("diff", "--name-only", "--no-renames", "-z", *revs).split("\0") if p]

    def untracked(self):
        if self.head:
            return []
        return [p for p in self.git("ls-files", "-z", "--others", "--exclude-standard").split("\0") if p]

    def hunks(self):
        """path → [Hunk] between the merge base and the head (worktree or revision)."""
        revs = [self.merge_base] + ([self.head] if self.head else [])
        output = self.git("diff", "-U0", "--no-color", "--no-renames", "--no-ext-diff", *revs, "--")
        hunks, path = {}, None
        for line in output.split("\n"):
            if line.startswith("--- a/"):
                path = line[len("--- a/"):]
            elif line.startswith("+++ b/"):
                path = line[len("+++ b/"):]
            elif line.startswith("@@") and path is not None:
                match = _HUNK.match(line)
                if match:
                    old_start, old_count, new_start, new_count = match.groups()
                    hunks.setdefault(path, []).append(Hunk(
                        int(old_start), 1 if old_count is None else int(old_count),
                        int(new_start), 1 if new_count is None else int(new_count)))
        return hunks

    def head_sources(self):
        """path → text of every graph file at the head."""
        if self.head:
            listing = self.git("ls-tree", "-r", "-z", "--name-only", self.head, "--", *GRAPH_PATHSPEC)
            paths = [p for p in listing.split("\0") if p and in_graph(p)]
            return self.read_revision(self.head, paths)
        listing = self.git("ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", *GRAPH_PATHSPEC)
        texts = {}
        for path in (p for p in listing.split("\0") if p and in_graph(p)):
            full = os.path.join(self.root, path)
            if os.path.isfile(full):
                with open(full, encoding="utf-8", errors="replace") as handle:
                    texts[path] = handle.read()
        return texts

    def read_revision(self, rev, paths):
        """path → text at `rev`; paths missing there are left out."""
        if not paths:
            return {}
        request = "".join(f"{rev}:{path}\n" for path in paths).encode()
        result = subprocess.run(["git", "cat-file", "--batch"], cwd=self.root, input=request,
                                capture_output=True, check=False)
        if result.returncode != 0:
            raise GitError("git cat-file --batch failed")
        data, texts, offset = result.stdout, {}, 0
        for path in paths:
            header_end = data.index(b"\n", offset)
            header = data[offset:header_end].split()
            offset = header_end + 1
            if len(header) < 3 or header[1] != b"blob":
                continue
            size = int(header[2])
            texts[path] = data[offset:offset + size].decode("utf-8", errors="replace")
            offset += size + 1
        return texts
