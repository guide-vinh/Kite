"""H01 to H10: what the branch adds to the code, against CLAUDE.md sections 3, 4 and 6. Old debt is listed, not failed."""
import json
import re
import subprocess

from model import Finding, Row, refuse
from repository import APP_CODE
from swift_source import SwiftSource

MAX_FILE_LINES = 300
MAX_FUNCTION_LINES = 40
COMMENT_LINES_ABOVE = 3
GUARD_OUTPUT_LINES = 6

FORBIDDEN = {
    "try!": re.compile(r"\btry!"),
    "as!": re.compile(r"\bas!"),
    "print": re.compile(r"(?<![.\w])(?<!func )(?:debugPrint|print)\("),
    "static shared": re.compile(r"\bstatic\s+(?:private\(set\)\s+)?(?:let|var)\s+shared\b"),
}
FORCE_UNWRAP = re.compile(r"(?<=[\w)\]}\"`])(?<!\btry)(?<!\bas)!(?!=)")
UNWRAPPED_TYPE = re.compile(r":\s*[\w.<>\[\]]+!")
FATAL_ERROR = re.compile(r"\bfatalError\(")
UNFINISHED = re.compile(r"\b(?:TODO|FIXME)\b")
MACHINE_PATH = re.compile(r"/Users/|/opt/homebrew|/usr/local/")
LOCALIZED_CALL = re.compile(
    r"(?:\b(?:Text|Button|Label|Toggle|Picker|Section|Menu|TextField|LabeledContent|Link|LocalizedStringKey"
    r"|LocalizedStringResource|CommandMenu)\(|\bString\(\s*localized:|\.(?:help|navigationTitle|accessibilityLabel"
    r"|accessibilityHint|accessibilityValue|alert|confirmationDialog)\()\s*$"
)
PLAIN_TEXT = re.compile(r"(?:\b(?:messageText|informativeText|toolTip|placeholderString)\s*=|\bNSMenuItem\(\s*title:)\s*$")
BEFORE_LITERAL = 80
INTERPOLATION = re.compile(r"\\\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\)")
SHORTCUT = re.compile(r"(?:\.keyboardShortcut\(|\bKeyEquivalent\(|\bkeyEquivalent\s*[:=])\s*$")
SHORTCUT_NAME = re.compile(r"\.keyboardShortcut\(\s*\.(?!defaultAction|cancelAction)\w+")
SHORTCUT_FILE = re.compile(r"(Shortcut|Keymap)[^/]*\.swift$")
TRY_OPTIONAL = re.compile(r"\btry\?")


class CodeRules:
    def __init__(self, repo, base, commit, changes):
        self.repo, self.base, self.commit = repo, base, commit
        self.swift = [change for change in changes if change.exists and change.edited and change.path.endswith(".swift")]
        self.changes = changes
        self.sources = {change.path: SwiftSource(repo.text(commit, change.path) or "") for change in self.swift}
        self.added = {change.path: repo.added_lines(base, commit, change) for change in self.swift}
        self.old = {change.path: SwiftSource("" if change.status == "A" else repo.text(base, change.old) or "")
                    for change in self.swift}
        self.app = [change.path for change in self.swift if APP_CODE.match(change.path)]

    def source_guards(self):  # H01
        with self.repo.checkout(self.commit) as folder:
            result = subprocess.run(["make", "-C", str(folder), "test-app-sources"], capture_output=True, text=True,
                                    errors="replace")
        if result.returncode == 0:
            return Row("make test-app-sources passed on a clean checkout")
        lines = [line for line in (result.stdout + result.stderr).splitlines() if line.strip()]
        return refuse("guards", "make test-app-sources failed: " + " / ".join(lines[-GUARD_OUTPUT_LINES:]))

    def file_length(self):  # H02
        row = Row(f"{len(self.swift)} changed Swift files, limit {MAX_FILE_LINES} lines")
        for path, source in self.sources.items():
            now, before = len(source.text.splitlines()), len(self.old[path].text.splitlines())
            if now > MAX_FILE_LINES:
                text = f"{path}: {now} lines (was {before})"
                (row.findings if now > before else row.debt).append(Finding(path, text))
        return row

    def function_length(self):  # H03
        row = Row(f"functions touched in {len(self.swift)} files, limit {MAX_FUNCTION_LINES} lines")
        for path, source in self.sources.items():
            before = {function.key: function.length for function in self.old[path].functions()}
            for function in source.functions():
                if function.length <= MAX_FUNCTION_LINES:
                    continue
                touched = self.added[path].intersection(range(function.first, function.last + 1))
                grew = touched and function.length > before.get(function.key, 0)
                text = f"{path}:{function.first}: {function.key[:50]} has {function.length} lines"
                (row.findings if grew else row.debt).append(Finding(path, text))
        return row

    def one_type(self):  # H04
        row = Row(f"top-level types of {len(self.swift)} files; private helpers do not count")
        for path, source in self.sources.items():
            types, before = source.types(), self.old[path].types()
            if len(types) > 1:
                text = f"{path}: {', '.join(types)}"
                (row.findings if set(types) - set(before) else row.debt).append(Finding(path, text))
        return row

    def _app_lines(self):
        for path in self.app:
            source = self.sources[path]
            for number in sorted(self.added[path]):
                if number <= len(source.code_lines):
                    yield path, number, source.code_lines[number - 1], source

    def forbidden(self):  # H05
        row = Row(f"added lines of {len(self.app)} app sources")
        for path, number, code, source in self._app_lines():
            names = [name for name, pattern in FORBIDDEN.items() if pattern.search(code)]
            if FORCE_UNWRAP.search(UNWRAPPED_TYPE.sub("", code)):
                names.append("force unwrap")
            if FATAL_ERROR.search(code) and not source.has_comment_near(number, COMMENT_LINES_ABOVE):
                names.append("fatalError without a comment")
            row.findings += [Finding(path, f"{path}:{number}: {name}") for name in names]
        for path, source in self.sources.items():
            row.findings += [Finding(path, f"{path}:{number}: unfinished work in a comment")
                             for number, text in sorted(source.comments.items())
                             if number in self.added[path] and UNFINISHED.search(text)]
        return row

    def _app_literals(self):
        for path in self.app:
            source = self.sources[path]
            for literal in source.literals:
                if literal.line in self.added[path]:
                    yield path, literal, source.code[max(0, literal.start - BEFORE_LITERAL):literal.start]

    def machine_paths(self):  # H06
        return Row(f"string literals added to {len(self.app)} app sources", [
            Finding(path, f"{path}:{literal.line}: a path of one machine")
            for path, literal, _ in self._app_literals() if MACHINE_PATH.search(literal.text)])

    def user_text(self):  # H07
        row, keys = Row("texts given to SwiftUI, String(localized:) and AppKit alerts"), None
        for path, literal, before in self._app_literals():
            if not re.search(r"[^\W\d_]", INTERPOLATION.sub("", literal.text)):
                continue
            if PLAIN_TEXT.search(before):
                row.findings.append(Finding(path, f"{path}:{literal.line}: plain text \"{literal.text[:40]}\""))
            elif LOCALIZED_CALL.search(before):
                keys = self._catalog_keys() if keys is None else keys
                pattern = "%.+".join(re.escape(part) for part in INTERPOLATION.split(literal.text))
                if literal.text not in keys and not any(re.fullmatch(pattern, key) for key in keys):
                    text = f"{path}:{literal.line}: \"{literal.text[:40]}\" is in no String Catalog"
                    row.findings.append(Finding(path, text))
        return row

    def _catalog_keys(self):
        keys = set()
        for path in self.repo.files(self.commit, ".xcstrings"):
            keys.update(json.loads(self.repo.text(self.commit, path)).get("strings", {}))
        return keys

    def optional_try(self):  # H08
        return Row(f"a comment on the line or up to {COMMENT_LINES_ABOVE} lines above", [
            Finding(path, f"{path}:{number}: try? without a comment")
            for path, number, code, source in self._app_lines()
            if TRY_OPTIONAL.search(code) and not source.has_comment_near(number, COMMENT_LINES_ABOVE)])

    def dependencies(self):  # H09
        row = Row("Package.swift, Package.resolved, project.yml and the pin file")
        for change in self.changes:
            name = change.path.rsplit("/", 1)[-1]
            if not change.exists or not change.edited:
                continue
            if name in ("Package.resolved", "app-package-pins.resolved"):
                row.findings.append(Finding(change.path, f"{change.path}: pinned packages changed"))
            elif name in ("Package.swift", "project.yml"):
                lines = (self.repo.text(self.commit, change.path) or "").splitlines()
                for number in sorted(self.repo.added_lines(self.base, self.commit, change)):
                    if re.search(r"\b(?:url|github|id)\s*:\s*\S*(?:://|/|@|\")", lines[number - 1]):
                        row.findings.append(Finding(change.path, f"{change.path}:{number}: a remote package"))
        return row

    def shortcuts(self):  # H10
        row = Row("key literals outside the files of ShortcutRegistry and the keymap")
        literals = [(path, literal.line) for path, literal, before in self._app_literals()
                    if SHORTCUT.search(before) and literal.text and not literal.text.startswith("\\")]
        names = [(path, number) for path, number, code, _ in self._app_lines() if SHORTCUT_NAME.search(code)]
        row.findings = [Finding(path, f"{path}:{number}: a shortcut of its own")
                        for path, number in literals + names if not SHORTCUT_FILE.search(path)]
        return row
