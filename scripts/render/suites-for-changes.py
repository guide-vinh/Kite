#!/usr/bin/env python3
"""Targeted renders (brief RV1-P2, item 3): the snapshot suites that host the changed code, and the render command.

usage: python3 -I scripts/render/suites-for-changes.py [--base REV] [--head REV] [--out DIR] [--full-matrix-hint]
                                                        [--coarse]
  --base   compare with the merge base of REV (default main) and HEAD; changes = committed since then, uncommitted
           and untracked files
  --head   compare base...REV instead (contents read from REV; no worktree changes), e.g. --base X^ --head X
  --out    the output folder written into the render command (default: <out-dir>)
  --full-matrix-hint  print KITE_RENDER_FULL=1 when a shared-chrome path changed (SHARED_CHROME_PATTERNS)
  --coarse type-level graph only (every type of a changed file is affected), for comparison

Every Swift file in App/, AppTests/ and Packages/*/Sources/ is scanned (scripts/render/swift_graph.py) and changed
lines are closed over references (scripts/render/change_graph.py). A suite (a type with @Tests in AppTests/Snapshots/)
is selected when its file changed or names an affected symbol. When unsure it selects more: every suite for a
non-Swift change outside NO_RENDER_PATTERNS, a changed Swift file that declares no type, or a file it cannot scan.
Output: one suite per line, each followed by a `# reason` line, then the command. Exit 2 on usage or git errors.
"""

import argparse
import fnmatch
import os
import subprocess
import sys

sys.dont_write_bytecode = True  # no __pycache__ next to the scripts
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from change_graph import Propagation, Units, build_index, known_types  # noqa: E402
from repo_changes import GitError, Repository, in_graph  # noqa: E402
from swift_graph import ParseError, SwiftFile  # noqa: E402

SUITE_ROOT = "AppTests/Snapshots/"
RENDER_COMMAND = "scripts/render/run-renders.sh"
FULL_MATRIX = "KITE_RENDER_FULL=1"
# Paths that never change a render. Everything else that is not Swift selects every suite.
NO_RENDER_PATTERNS = ("docs/*", "*.md", "Packages/*/Tests/*", "scripts/render/*", "scripts/render-diff/*",
                      "scripts/test-render-scripts.sh", "scripts/live-check/*", ".gitignore")
# Design sources under docs/ that generate app resources (`make themes`): treated as render input.
RENDER_DOCS_PATTERNS = ("docs/design/*.json",)
# Shared chrome (brief RV1 item 6): a change here asks for the full variant matrix.
SHARED_CHROME_PATTERNS = (
    "App/Views/Terminal/TabStrip/TerminalTabBarView.swift", "App/Views/Terminal/TabStrip/TerminalTabButton.swift",
    "App/Views/Terminal/TerminalHeaderButtons.swift", "App/Models/Terminal/TabStrip/TerminalTabStrip*.swift",
    "App/Models/Terminal/TabStrip/TerminalPill*.swift", "App/Models/Terminal/TabStrip/TerminalTabWidth.swift",
    "App/Constants/Layout+Chips.swift", "App/Views/Projects/Rail/*", "App/Constants/*ProjectRail.swift",
    "App/Views/Window/Chrome/*", "App/Views/Window/EnvironmentValues+*.swift", "App/Views/Window/FullScreen*.swift",
    "App/Views/Window/NonRestorable*.swift", "App/Views/Window/Project*.swift", "App/Views/Window/Window*.swift",
    "App/Views/Window/TerminalTabsPublisher.swift", "App/Views/Window/WorkspacePublisher.swift",
    "App/Constants/Layout+Chrome.swift", "App/Constants/Layout+Tokens.swift",
    "App/Constants/Typography*.swift", "App/Constants/TypeRamp.swift", "App/Constants/TextScale.swift",
    "App/Constants/SidebarTypography.swift", "App/Theme/*", "App/Constants/Palette.swift",
    "App/Constants/ColorAssetName.swift", "App/Resources/Assets.xcassets/*", "docs/design/themes/*",
)


def matches(path, patterns):
    return any(fnmatch.fnmatch(path, pattern) for pattern in patterns)


def classify(paths):
    """(swift paths in the graph, ignored paths, reasons to select every suite)."""
    swift, ignored, everything = [], [], []
    for path in paths:
        if in_graph(path):
            swift.append(path)
        elif matches(path, NO_RENDER_PATTERNS) and not matches(path, RENDER_DOCS_PATTERNS):
            ignored.append(path)
        elif path.endswith(".swift"):
            everything.append(f"Swift file outside the app graph: {path}")
        else:
            everything.append(f"not Swift: {path}")
    return swift, ignored, everything


def scan(texts):
    files, failures = {}, []
    for path, text in texts.items():
        try:
            files[path] = SwiftFile(path, text)
        except ParseError as error:
            failures.append(f"cannot scan {path}: {error}")
    return files, failures


def changed_units(repo, files, swift_paths, units):
    """(units on changed code lines with their file, reasons to select every suite, comment-only paths)."""
    hunks, untracked = repo.hunks(), set(repo.untracked())
    old_paths = [p for p in swift_paths if p not in untracked]
    old_files, _ = scan(repo.read_revision(repo.merge_base, old_paths))
    seeds, everything, quiet = [], [], []
    for path in swift_paths:
        source, old = files.get(path), old_files.get(path)
        if source is None and old is None:
            everything.append(f"cannot read {path}")
            continue
        if source is None:  # deleted: every unit it declared
            seeds.extend((unit, path) for unit in units.of_file(old))
            continue
        if not source.declares_type():
            everything.append(f"{path} declares no type")
            continue
        lines = sorted(source.code_lines) if path in untracked else code_positions(source, old, hunks.get(path, []))
        if not lines:
            quiet.append(path)
        for line in lines:
            seeds.extend((unit, path) for unit in units.at(source, line))
    return seeds, everything, quiet


def code_positions(source, old, hunks):
    """Lines of the new file in hunks that add or remove code (not blank or comment-only)."""
    positions = []
    for hunk in hunks:
        adds = any(line in source.code_lines for line in hunk.new_lines)
        removes = any(old is None or line in old.code_lines for line in hunk.old_lines)
        if adds or removes:
            positions.extend(hunk.positions)
    return positions


def find_suites(files):
    """suite name → its files in AppTests/Snapshots/ (types and extensions that hold an @Test)."""
    suites = {}
    for path, source in files.items():
        if path.startswith(SUITE_ROOT):
            for decl in source.decls:
                if decl.kind in ("type", "extension") and any(decl.contains(t) for t in source.test_lines):
                    suites.setdefault(decl.name, []).append(path)
    return suites


def drop_unit_tests(files):
    """Removes test files outside AppTests/Snapshots/ (not render input); returns their paths."""
    tests = [p for p, source in files.items() if source.test_lines and not p.startswith(SUITE_ROOT)]
    for path in tests:
        del files[path]
    return set(tests)


def select(suites, changed, propagation):
    """suite → reason, for the selected suites."""
    chosen = {}
    for suite, paths in sorted(suites.items()):
        own = [p for p in paths if p in changed]
        hit = next((propagation.file_hits[p] for p in paths if p in propagation.file_hits), None)
        if own:
            chosen[suite] = f"its file changed ({', '.join(own)})"
        elif hit is not None:
            names, origin = propagation.chain(hit)
            chosen[suite] = f"references {' → '.join(names)} (changed: {origin})"
    return chosen


def print_result(args, repo, changed, chosen, total, notes):
    head = args.head or "worktree"
    print(f"# base {args.base} (merge base {repo.merge_base[:9]}), head {head}: {len(changed)} changed files")
    for note in notes:
        print(f"# {note}")
    for suite, reason in chosen.items():
        print(suite)
        print(f"# {suite}: {reason}")
    print(f"# {len(chosen)} of {total} suites")
    if not chosen:
        print("# nothing to render")
        return
    prefix = ""
    if args.full_matrix_hint:
        chrome = [p for p in changed if matches(p, SHARED_CHROME_PATTERNS)]
        if chrome:
            print(f"{FULL_MATRIX}  # shared chrome changed: {', '.join(chrome[:3])}"
                  + (f" (+{len(chrome) - 3} more)" if len(chrome) > 3 else ""))
            prefix = FULL_MATRIX + " "
    print(f"{prefix}{RENDER_COMMAND} {args.out} {' '.join(chosen)}")


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--base", default="main")
    parser.add_argument("--head", default=None)
    parser.add_argument("--out", default="<out-dir>")
    parser.add_argument("--full-matrix-hint", action="store_true")
    parser.add_argument("--coarse", action="store_true")
    args = parser.parse_args()
    try:
        root = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, check=True,
                              text=True).stdout.strip()
        repo = Repository(root, args.base, args.head)
        changed = repo.changed_paths()
        swift, ignored, everything = classify(changed)
        files, failures = scan(repo.head_sources())
        everything += failures
        all_types = known_types(files)
        unit_tests = drop_unit_tests(files)
        ignored += [p for p in swift if p in unit_tests]
        swift = [p for p in swift if p not in unit_tests]
        notes = [f"ignored (no render input): {p}" for p in ignored]
        units = Units(all_types, args.coarse)
        propagation = Propagation(files, build_index(files), units)
        if swift and not everything:
            seeds, more, quiet = changed_units(repo, files, swift, units)
            everything += more
            notes += [f"comments only: {p}" for p in quiet]
            for unit, path in seeds:
                propagation.add(unit, None, path)
            propagation.run()
    except (GitError, subprocess.CalledProcessError) as error:
        print(f"suites-for-changes: {error}", file=sys.stderr)
        return 2
    suites = find_suites(files)
    if everything:
        notes = [f"every suite: {why}" for why in everything[:5]] + notes
        chosen = {suite: "every suite (see above)" for suite in sorted(suites)}
    else:
        chosen = select(suites, set(changed), propagation)
    print_result(args, repo, changed, chosen, len(suites), notes)
    return 0


if __name__ == "__main__":
    sys.exit(main())
