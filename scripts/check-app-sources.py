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
  ChatContentLog       HYGIENE (privacy ADR 2026-12-02 chat view reads one session's content; CLAUDE.md §6): Chat code
                       never logs message content. In the Chat sources (App/ Swift files in a `Chat` folder or named
                       `*Chat*`, and Packages/ProcessKit/Sources/ProcessKit/ChatTranscript/), a `logger.`/`log.` call
                       (debug, info, notice, error, fault, warning, trace, critical, log) interpolates only counts,
                       durations and log labels: an interpolated expression ending in `.count` or `.logLabel` passes;
                       any other one naming content (text, content, message, prompt, markdown, title, summary, input,
                       output, result, line, item, data, string, path, url, name, error, description, body) fails.
  SettingsFocusStop    AUDIT3 ST15 / KB2: every Settings keyboard stop is a labelled accessibility element. Under
                       App/Views/Settings/, `.focusable(` is called only in SettingsFocusStop.swift; every other
                       view makes a stop with `.settingsFocusStop(label:)`.
  AppActivation        AUDIT3 item 8: only App/Services/Window/AppActivator.swift activates Kite (it does nothing in the
                       test host, whose bundle id is Kite's). No other App/ Swift source calls `NSApp.activate(`,
                       `.activate(ignoringOtherApps`, `orderFrontRegardless` or `NSRunningApplication.current.activate`.
  TestWindowScreen     TESTHOSTSCREEN (ADR 2026-12-05 test-host-windows-off-the-main-screen): no test window shows on
                       the person's main screen. A Swift file under Packages/<kit>/Tests/ (outside .build/) calls
                       `orderFront(`, `makeKeyAndOrderFront(` or `orderFrontRegardless(` only as
                       `TestWindowScreen.orderFront(` (the kit's TestWindowScreen.swift itself excepted). App tests
                       run in the test host, whose window placer moves every window it shows: the guard checks that
                       App/Services/LiveCheck/LiveCheckWindowPlacer+TestHost.swift exists and that
                       KiteAppDelegate.swift starts it. No Swift file under AppTests/ or Packages/<kit>/Tests/
                       calls `.miniaturize(` or `.performMiniaturize(`: the Dock's animation of a real miniaturize
                       crosses the main screen whatever screen the window is on (use a window that reports
                       `isMiniaturized`, AppTests/Fakes/MiniaturizedStateWindow.swift).
  AppFolders           ADR 2026-12-09 app-folders-by-feature: App/Models, App/ViewModels, App/Views and App/Services
                       hold Swift files only in feature folders, at most MAX_FOLDER_SOURCES directly in one folder.
                       AppEnvironment.swift and its extensions are in App/Composition/ and nowhere else.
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
CHAT_PACKAGE_SOURCES = os.path.join("Packages", "ProcessKit", "Sources", "ProcessKit", "ChatTranscript")
MIN_CHAT_SOURCES = 50
MIN_CHAT_LOG_CALLS = 5
LOG_CALL = re.compile(r"\b(?:logger|log)\s*\.\s*(?:debug|info|notice|error|fault|warning|trace|critical|log)\s*\(")
LOG_SAFE_ENDING = re.compile(r"\.(?:count|logLabel)$")
CONTENT_WORDS = {
    "text", "content", "message", "prompt", "markdown", "title", "summary", "input", "output", "result", "line",
    "item", "data", "string", "path", "url", "name", "error", "description", "body",
}
APP_ACTIVATOR = os.path.join("App", "Services", "Window", "AppActivator.swift")
ACTIVATION_FORBIDDEN = (
    "NSApp.activate(", ".activate(ignoringOtherApps", "orderFrontRegardless", "NSRunningApplication.current.activate"
)
TEST_WINDOW_HELPER = "TestWindowScreen.swift"
RAW_ORDER_FRONT = re.compile(r"(?<!TestWindowScreen\.)\b(orderFront|makeKeyAndOrderFront|orderFrontRegardless)\s*\(")
TEST_HOST_PLACER = os.path.join("App", "Services", "LiveCheck", "LiveCheckWindowPlacer+TestHost.swift")
APP_DELEGATE = os.path.join("App", "KiteAppDelegate.swift")
TEST_HOST_START = "LiveCheckWindowPlacer.installForTestHost("
MINIATURIZE = re.compile(r"\.(miniaturize|performMiniaturize)\s*\(")
APP_TESTS = "AppTests"
MIN_APP_TEST_SOURCES = 100
MIN_PACKAGE_TEST_SOURCES = 100
MIN_TEST_WINDOW_HELPERS = 2
SETTINGS_VIEWS = os.path.join("App", "Views", "Settings")
SETTINGS_FOCUS_STOP_FILE = "SettingsFocusStop.swift"
MIN_SETTINGS_SOURCES = 10
MIN_SETTINGS_FOCUS_STOPS = 4
LAYERS = ("Models", "ViewModels", "Views", "Services")
MAX_FOLDER_SOURCES = 40
COMPOSITION = os.path.join("App", "Composition")
COMPOSITION_FILE = re.compile(r"AppEnvironment(\+.*)?\.swift")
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


def chat_sources(root, sources):
    """The Chat view's Swift sources: App/ files in a `Chat` folder or named `*Chat*`, and the transcript reader."""
    app = [p for p in sources if f"{os.sep}Chat{os.sep}" in p or "Chat" in os.path.basename(p)]
    return app + files_under(os.path.join(root, CHAT_PACKAGE_SOURCES), ".swift")


def interpolations(call):
    """The expressions interpolated (`\\(...)`) in one call's text, each without its format/privacy arguments."""
    found = []
    for match in re.finditer(r"\\\(", call):
        expression = call[match.end():call_end(call, match.end()) - 1]
        found.append(re.split(r",\s*(?:privacy|format|align)\s*:", expression)[0].strip())
    return found


def names_content(expression):
    """Whether an interpolated expression may carry message content: one of its words is a content word."""
    if LOG_SAFE_ENDING.search(expression):
        return False
    words = re.findall(r"[A-Z]?[a-z]+|[A-Z]+(?![a-z])", expression)
    return any(word.lower() in CONTENT_WORDS for word in words)


def chat_log_guard(root, sources):
    name = "ChatContentLog"
    chat = chat_sources(root, sources)
    issues = []
    if len(chat) <= MIN_CHAT_SOURCES:
        issues.append(f"{name}: the guard must really read the Chat sources ({len(chat)} files)")
    calls = 0
    for path in chat:
        with open(path, encoding="utf-8") as handle:
            text = handle.read()
        for match in LOG_CALL.finditer(text):
            calls += 1
            line = text.count("\n", 0, match.start()) + 1
            for expression in interpolations(text[match.end():call_end(text, match.end())]):
                if names_content(expression):
                    issues.append(f"{name}: {os.path.relpath(path, root)}:{line} logs {expression}")
    if calls < MIN_CHAT_LOG_CALLS:
        issues.append(f"{name}: the guard must really read the Chat log calls ({calls} found)")
    return issues


def settings_focus_guard(root):
    name = "SettingsFocusStop"
    folder = os.path.join(root, SETTINGS_VIEWS)
    sources = files_under(folder, ".swift")
    issues = []
    if len(sources) <= MIN_SETTINGS_SOURCES:
        issues.append(f"{name}: the guard must really read the Settings views ({len(sources)} files)")
    stops = 0
    for path in sources:
        with open(path, encoding="utf-8") as handle:
            lines = handle.read().splitlines()
        relative = os.path.relpath(path, root)
        for number, line in enumerate(lines, start=1):
            code = line.split("//", 1)[0]
            stops += code.count(".settingsFocusStop(")
            if ".focusable(" in code and os.path.basename(path) != SETTINGS_FOCUS_STOP_FILE:
                issues.append(f"{name}: {relative}:{number} calls .focusable( (use .settingsFocusStop(label:))")
    if stops < MIN_SETTINGS_FOCUS_STOPS:
        issues.append(f"{name}: the guard must really read the focus stops ({stops} found)")
    return issues


def activation_guard(root, sources):
    name = "AppActivation"
    issues = []
    activator_found = False
    for path in sources:
        relative = os.path.relpath(path, root)
        if relative == APP_ACTIVATOR:
            activator_found = True
            continue
        with open(path, encoding="utf-8") as handle:
            lines = handle.read().splitlines()
        for number, line in enumerate(lines, start=1):
            code = line.split("//", 1)[0]
            for needle in ACTIVATION_FORBIDDEN:
                if needle in code:
                    issues.append(f"{name}: {relative}:{number} calls {needle} (use AppActivator.activate())")
    if not activator_found:
        issues.append(f"{name}: the guard must really read {APP_ACTIVATOR}")
    return issues


def package_test_sources(root):
    """Every Swift file under Packages/<kit>/Tests/, outside .build/."""
    packages = os.path.join(root, "Packages")
    found = []
    for kit in sorted(os.listdir(packages)):
        tests = os.path.join(packages, kit, "Tests")
        if os.path.isdir(tests):
            found += [path for path in files_under(tests, ".swift") if f"{os.sep}.build{os.sep}" not in path]
    return found


def test_window_guard(root):
    name = "TestWindowScreen"
    issues = []
    sources = package_test_sources(root)
    helpers = [path for path in sources if os.path.basename(path) == TEST_WINDOW_HELPER]
    if len(sources) <= MIN_PACKAGE_TEST_SOURCES:
        issues.append(f"{name}: the guard must really read the package tests ({len(sources)} files)")
    if len(helpers) < MIN_TEST_WINDOW_HELPERS:
        issues.append(f"{name}: the guard must really read the kits' {TEST_WINDOW_HELPER} ({len(helpers)} files)")
    for path in sources:
        if os.path.basename(path) == TEST_WINDOW_HELPER:
            continue
        relative = os.path.relpath(path, root)
        with open(path, encoding="utf-8") as handle:
            lines = handle.read().splitlines()
        for number, line in enumerate(lines, start=1):
            match = RAW_ORDER_FRONT.search(line.split("//", 1)[0])
            if match:
                issues.append(f"{name}: {relative}:{number} calls {match.group(1)}( (use TestWindowScreen.orderFront)")
    app_tests = files_under(os.path.join(root, APP_TESTS), ".swift")
    if len(app_tests) <= MIN_APP_TEST_SOURCES:
        issues.append(f"{name}: the guard must really read the app tests ({len(app_tests)} files)")
    for path in app_tests + sources:
        relative = os.path.relpath(path, root)
        with open(path, encoding="utf-8") as handle:
            lines = handle.read().splitlines()
        for number, line in enumerate(lines, start=1):
            match = MINIATURIZE.search(line.split("//", 1)[0])
            if match:
                issues.append(
                    f"{name}: {relative}:{number} calls {match.group(1)}( (the Dock animates it across the main "
                    "screen; use MiniaturizedStateWindow)"
                )
    if not os.path.isfile(os.path.join(root, TEST_HOST_PLACER)):
        issues.append(f"{name}: the guard must really read {TEST_HOST_PLACER}")
    delegate = os.path.join(root, APP_DELEGATE)
    started = False
    if os.path.isfile(delegate):
        with open(delegate, encoding="utf-8") as handle:
            started = TEST_HOST_START in handle.read()
    if not started:
        issues.append(f"{name}: {APP_DELEGATE} does not start the test host's window placer ({TEST_HOST_START})")
    return issues


def app_folders_guard(root, sources):
    name = "AppFolders"
    issues = []
    folders = {}
    for path in sources:
        folder, file = os.path.split(os.path.relpath(path, root))
        folders.setdefault(folder, []).append(file)
        if COMPOSITION_FILE.fullmatch(file) and folder != COMPOSITION:
            issues.append(f"{name}: {os.path.join(folder, file)} belongs in {COMPOSITION}/")
    for layer in LAYERS:
        top = os.path.join("App", layer)
        inside = {folder: files for folder, files in folders.items() if folder.startswith(top + os.sep)}
        if not inside:
            issues.append(f"{name}: the guard must really read the feature folders of {top}")
        for file in folders.get(top, []):
            issues.append(f"{name}: {os.path.join(top, file)} lies directly in {top}/ (move it to a feature folder)")
        for folder, files in sorted(inside.items()):
            if len(files) > MAX_FOLDER_SOURCES:
                issues.append(
                    f"{name}: {folder} holds {len(files)} Swift files, over {MAX_FOLDER_SOURCES} "
                    "(group them in subfolders)"
                )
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
    issues += chat_log_guard(root, sources)
    issues += settings_focus_guard(root)
    issues += activation_guard(root, sources)
    issues += test_window_guard(root)
    issues += app_folders_guard(root, sources)
    for issue in issues:
        print(issue)
    if issues:
        print(f"check-app-sources: {len(issues)} issue(s)", file=sys.stderr)
        return 1
    print(f"check-app-sources: ok ({len(sources)} App sources)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
