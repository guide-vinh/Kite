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
  CatalogCompleteness  RELCHECK item 7: every key of every String Catalog under App/ or Packages/ (outside .build/)
                       is complete in English and Vietnamese: a "vi" localization exists, and every string unit of
                       "vi" and of "en" (when present; else the key is the English text) is "translated" with a
                       non-empty value, plural and device variations and substitutions included. Keys marked
                       shouldTranslate: false and stale keys (no longer in the code) are skipped.
  ViewLocale           VIRAIL (after ERRLOC/VIGIT): a view words its text in its SwiftUI locale, not the process's
                       language. Under App/Views/, a `String(localized:)` call must pass `bundle:`, and a call to a
                       `Type.function(` declared outside App/Views/ whose every overload defaults
                       `bundle: Bundle = .main` must pass `bundle:` (the view's `LocalizedBundle.bundle(for: locale)`).
                       A deliberate process-language read sits right under a `// process-language: <reason>` line.
Each guard also fails when it read too little to mean anything (the "must really read" checks).

Usage: python3 -I scripts/check-app-sources.py [<repository root>]   (default: the checkout this script is in)
Prints one line per issue. Exit status: 0 clean, 1 on any issue, 2 when App/ or Packages/ is missing.
"""

import json
import os
import re
import sys

MIN_SOURCES = 100
MIN_CATALOGS = 10
MIN_VIETNAMESE_VALUES = 100
CURSOR_FORBIDDEN = ("NSCursor.pop", ".push()")
GIT_FORBIDDEN = ("deleteUntrackedFilesDestructively", '"clean"')
FORBIDDEN_WORD = "folder"
MIN_LOCALIZED_FUNCTIONS = 50
VIEWS = os.path.join("App", "Views")
EXEMPT = "// process-language: "
DEFAULT_BUNDLE = re.compile(r"bundle:\s*Bundle\s*=\s*\.main\b")
TYPE_DECLARATION = re.compile(
    r"^\s*(?:(?:private|fileprivate|public|internal|final)\s+)*(?:enum|struct|class|extension)\s+(\w+)", re.M
)
STATIC_FUNCTION = re.compile(r"\bstatic\s+func\s+(\w+)\s*\(")
VIETNAMESE = "vi"
ENGLISH = "en"
TRANSLATED = "translated"
STALE = "stale"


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


def catalogs_under(root):
    catalogs = []
    for folder in ("App", "Packages"):
        catalogs += [p for p in files_under(os.path.join(root, folder), ".xcstrings") if "/.build/" not in p]
    return catalogs


def string_units(node):
    """Every stringUnit dict under a localization node (variations and substitutions included)."""
    if not isinstance(node, dict):
        return []
    units = [node["stringUnit"]] if isinstance(node.get("stringUnit"), dict) else []
    for key, child in node.items():
        if key != "stringUnit":
            units += string_units(child)
    return units


def localization_problem(localizations, language):
    """Why <language> of one key is incomplete, or None."""
    if language not in localizations:
        return f"no {language}"
    units = string_units(localizations[language])
    if not units:
        return f"{language} has no string unit"
    for unit in units:
        if unit.get("state") != TRANSLATED:
            return f"{language} is {unit.get('state') or 'without a state'}"
        if not isinstance(unit.get("value"), str) or not unit["value"].strip():
            return f"{language} is empty"
    return None


def completeness_guard(root):
    name = "CatalogCompleteness"
    catalogs = catalogs_under(root)
    issues = []
    if len(catalogs) <= MIN_CATALOGS:
        issues.append(f"{name}: the guard must really read the catalogs ({len(catalogs)} files)")
    for catalog in catalogs:
        with open(catalog, encoding="utf-8") as handle:
            strings = json.load(handle).get("strings", {})
        for key, entry in strings.items():
            entry = entry if isinstance(entry, dict) else {}
            if entry.get("shouldTranslate") is False or entry.get("extractionState") == STALE:
                continue
            localizations = entry.get("localizations", {})
            problem = localization_problem(localizations, VIETNAMESE)
            if problem is None and ENGLISH in localizations:
                problem = localization_problem(localizations, ENGLISH)
            if problem:
                issues.append(f"{name}: {os.path.basename(catalog)} {key}: {problem}")
    return issues


def wording_guard(root):
    name = "VietnameseWording"
    catalogs = catalogs_under(root)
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


def call_end(text, start):
    """The index after the parenthesis that closes the one before `start`."""
    depth, index = 1, start
    while depth and index < len(text):
        depth += {"(": 1, ")": -1}.get(text[index], 0)
        index += 1
    return index


def localized_functions(sources):
    """`Type.function` pairs declared outside App/Views/ whose every overload defaults `bundle:` to `.main`."""
    overloads = {}
    for path in sources:
        if f"{os.sep}{VIEWS}{os.sep}" in path:
            continue
        with open(path, encoding="utf-8") as handle:
            text = handle.read()
        types = [(match.start(), match.group(1)) for match in TYPE_DECLARATION.finditer(text)]
        for match in STATIC_FUNCTION.finditer(text):
            owners = [name for start, name in types if start < match.start()]
            if owners:
                signature = text[match.start():call_end(text, match.end())]
                key = f"{owners[-1]}.{match.group(1)}"
                overloads.setdefault(key, []).append(bool(DEFAULT_BUNDLE.search(signature)))
    return {key for key, defaults in overloads.items() if all(defaults)}


def unbundled_calls(text, pattern):
    """Line numbers of the calls matching `pattern` that pass no `bundle:` and are not marked process-language."""
    lines = text.split("\n")
    found = []
    for match in re.finditer(pattern, text):
        line = text.count("\n", 0, match.start())
        if "bundle:" in text[match.start():call_end(text, match.end())]:
            continue
        if line > 0 and EXEMPT in lines[line - 1]:
            continue
        found.append(line + 1)
    return found


def view_locale_guard(root, sources):
    name = "ViewLocale"
    functions = localized_functions(sources)
    issues = []
    if len(functions) <= MIN_LOCALIZED_FUNCTIONS:
        issues.append(f"{name}: the guard must really read the localized functions ({len(functions)} found)")
    views = [path for path in sources if f"{os.sep}{VIEWS}{os.sep}" in path]
    calls = r"\bString\(\s*localized:"
    if functions:
        calls += r"|\b(?:" + "|".join(re.escape(key) for key in sorted(functions)) + r")\("
    for path in views:
        with open(path, encoding="utf-8") as handle:
            text = handle.read()
        for line in unbundled_calls(text, calls):
            issues.append(f"{name}: {os.path.relpath(path, root)}:{line} resolves text without the view's bundle")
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
    issues += completeness_guard(root)
    issues += view_locale_guard(root, sources)
    for issue in issues:
        print(issue)
    if issues:
        print(f"check-app-sources: {len(issues)} issue(s)", file=sys.stderr)
        return 1
    print(f"check-app-sources: ok ({len(sources)} App sources)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
