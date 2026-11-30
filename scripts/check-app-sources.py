#!/usr/bin/env python3
"""Source guards that read the repository (ADR 2026-11-30 test-host-outside-documents).

They were hosted app tests (AppTests/CursorStackGuardTests, GitChangesGuardTests, VietnameseWordingTests) that read
App/ and Packages/ through #filePath. The test host must never read the checkout, which may sit in ~/Documents (LC2
TESTHANG), so `make test` runs them here, under the terminal. Same rules, same messages:
  CursorStackGuard     UX1-13: no App/ Swift source pushes or pops the cursor stack (`NSCursor.pop`, `.push()`).
  GitChangesGuard      brief 29B round 2, requirement 1: untracked files go to the Trash, never away for good. No App/
                       Swift source names `deleteUntrackedFilesDestructively` or `"clean"` (`git clean`).
  VietnameseWording    ADR 2026-11-27 vi-uses-thu-muc-not-folder: no Vietnamese value of a String Catalog under App/
                       or Packages/ (outside .build/) says "folder", in any case, plural and device variations included.
Each guard also fails when it read too little to mean anything (the "must really read" checks).

Usage: python3 -I scripts/check-app-sources.py [<repository root>]   (default: the checkout this script is in)
Prints one line per issue. Exit status: 0 clean, 1 on any issue, 2 when App/ or Packages/ is missing.
"""

import json
import os
import sys

MIN_SOURCES = 100
MIN_CATALOGS = 10
MIN_VIETNAMESE_VALUES = 100
CURSOR_FORBIDDEN = ("NSCursor.pop", ".push()")
GIT_FORBIDDEN = ("deleteUntrackedFilesDestructively", '"clean"')
FORBIDDEN_WORD = "folder"
VIETNAMESE = "vi"


def files_under(root, extension):
    """Every file with the extension under root, hidden ones included, symlinked folders not followed."""
    found = []
    for folder, _, names in os.walk(root):
        found += [os.path.join(folder, name) for name in names if name.endswith(extension)]
    return sorted(found)


def source_guard(name, sources, forbidden):
    issues = []
    if len(sources) <= MIN_SOURCES:
        issues.append(f"{name}: the guard must really read the sources ({len(sources)} files)")
    for path in sources:
        with open(path, encoding="utf-8") as handle:
            text = handle.read()
        for needle in forbidden:
            if needle in text:
                issues.append(f"{name}: {os.path.basename(path)} contains {needle}")
    return issues


def string_values(node):
    """Every stringUnit.value under a localization node."""
    if not isinstance(node, dict):
        return []
    result = []
    unit = node.get("stringUnit")
    if isinstance(unit, dict) and isinstance(unit.get("value"), str):
        result.append(unit["value"])
    for key, child in node.items():
        if key != "stringUnit":
            result += string_values(child)
    return result


def vietnamese_values(catalog):
    with open(catalog, encoding="utf-8") as handle:
        strings = json.load(handle).get("strings", {})
    pairs = []
    for key, entry in strings.items():
        localizations = entry.get("localizations", {}) if isinstance(entry, dict) else {}
        if VIETNAMESE in localizations:
            pairs += [(key, value) for value in string_values(localizations[VIETNAMESE])]
    return pairs


def wording_guard(root):
    name = "VietnameseWording"
    catalogs = []
    for folder in ("App", "Packages"):
        catalogs += [p for p in files_under(os.path.join(root, folder), ".xcstrings") if "/.build/" not in p]
    issues = []
    if len(catalogs) <= MIN_CATALOGS:
        issues.append(f"{name}: the guard must really read the catalogs ({len(catalogs)} files)")
    checked = 0
    for catalog in catalogs:
        for key, value in vietnamese_values(catalog):
            checked += 1
            if FORBIDDEN_WORD in value.lower():
                issues.append(f"{name}: {os.path.basename(catalog)} {key}: {value}")
    if checked <= MIN_VIETNAMESE_VALUES:
        issues.append(f"{name}: the guard must really read Vietnamese values ({checked} values)")
    return issues


def main(arguments):
    default_root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    root = os.path.abspath(arguments[0] if arguments else default_root)
    for folder in ("App", "Packages"):
        if not os.path.isdir(os.path.join(root, folder)):
            print(f"check-app-sources: directory not found: {os.path.join(root, folder)}", file=sys.stderr)
            return 2
    sources = files_under(os.path.join(root, "App"), ".swift")
    issues = source_guard("CursorStackGuard", sources, CURSOR_FORBIDDEN)
    issues += source_guard("GitChangesGuard", sources, GIT_FORBIDDEN)
    issues += wording_guard(root)
    for issue in issues:
        print(issue)
    if issues:
        print(f"check-app-sources: {len(issues)} issue(s)", file=sys.stderr)
        return 1
    print(f"check-app-sources: ok ({len(sources)} App sources)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
