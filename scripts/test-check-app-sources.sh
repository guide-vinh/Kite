#!/bin/bash
# Self-test of scripts/check-app-sources.py (ADR 2026-11-30 test-host-outside-documents): the real tree passes; a copy
# of App/, the chat transcript reader and the Packages/ catalogs passes; each sabotaged copy fails with its guard's message (String Catalog
# completeness in English and Vietnamese too, RELCHECK item 7); too small a tree fails
# the "must really read" checks; a missing folder exits 2. Part of `make test`.

set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root="$script_dir/.."
check="$script_dir/check-app-sources.py"
work=$(mktemp -d "${TMPDIR:-/tmp}/check-app-sources.XXXXXX")
trap 'rm -rf "$work"' EXIT
failures=0

fail() { echo "FAIL $1"; failures=$((failures + 1)); }

chat_package=Packages/ProcessKit/Sources/ProcessKit/ChatTranscript

# A fresh copy of App/, of the app tests' Swift sources, of the chat transcript reader and of every catalog and
# package test source under Packages/ (outside .build/) at <dir>.
copy_tree() { # <dir>
    mkdir -p "$1/Packages" "$1/$(dirname "$chat_package")"
    cp -Rc "$root/App" "$1/App" 2> /dev/null || cp -R "$root/App" "$1/App"
    cp -R "$root/$chat_package" "$1/$chat_package"
    (cd "$root" && find AppTests Packages \( -path 'AppTests/*.swift' -o -path 'Packages/*/Tests/*.swift' \) \
        -not -path '*/.build/*' -print0 \
        | tar -cf - --null -T -) | tar -xf - -C "$1"
    (cd "$root" && find Packages -name '*.xcstrings' -not -path '*/.build/*' -print0) \
        | while IFS= read -r -d '' catalog; do
            mkdir -p "$1/$(dirname "$catalog")"
            cp "$root/$catalog" "$1/$catalog"
        done
}

# Runs the check on <dir> and expects <status> and, when given, an output line containing <text>.
expect() { # <name> <dir> <status> [<text>]
    local output status
    output=$(python3 -I "$check" "$2" 2>&1)
    status=$?
    [ "$status" -eq "$3" ] || { fail "$1: exit $status, expected $3"; printf '%s\n' "$output" | head -5; return; }
    if [ -n "${4:-}" ] && ! grep -qF -- "$4" <<< "$output"; then
        fail "$1: no line with '$4'"
        printf '%s\n' "$output" | head -5
    fi
}

# Copies the tree to <name>, appends <line> to an App/ Swift source and expects a failure naming <text>.
sabotage_source() { # <name> <line> <text>
    local dir="$work/$1" file
    copy_tree "$dir"
    file=$(find "$dir/App" -name '*.swift' | LC_ALL=C sort | head -1)
    printf '\n%s\n' "$2" >> "$file"
    expect "$1" "$dir" 1 "$3: $(basename "$file") contains"
}

expect "real tree" "$root" 0 "check-app-sources: ok"
copy_tree "$work/copy"
expect "unchanged copy" "$work/copy" 0 "check-app-sources: ok"

sabotage_source cursor-pop 'func f() { NSCursor.pop() }' CursorStackGuard
sabotage_source cursor-push 'func f() { NSCursor.pointingHand.push() }' CursorStackGuard
sabotage_source destructive-delete 'func f() { service.deleteUntrackedFilesDestructively() }' GitChangesGuard
sabotage_source git-clean 'let arguments = ["clean", "-fd"]' GitChangesGuard

# A view that resolves its text in the process's language (VIRAIL): a bare String(localized:), a model text call
# without the view's bundle; a marked process-language read and a call that passes the bundle pass.
sabotage_view() { # <name> <expected status> <lines...>
    local name="$1" status="$2" dir="$work/$1"
    shift 2
    copy_tree "$dir"
    printf '%s\n' "$@" > "$dir/App/Views/Shared/ZZSabotageView.swift"
    if [ "$status" -eq 0 ]; then
        expect "$name" "$dir" 0 "check-app-sources: ok"
    else
        expect "$name" "$dir" 1 "ViewLocale: App/Views/Shared/ZZSabotageView.swift:$status resolves text without"
    fi
}
sabotage_view view-string 2 'import SwiftUI' 'let a = String(localized: "projectRail.label", table: "ProjectRail")'
sabotage_view view-model-call 3 'import SwiftUI' 'let a = 1' 'let b = TerminalMaximizeHelpText.text(' \
    '    isMaximized: true, keymap: keymap' ')'
sabotage_view view-search-call 1 'let a = SearchText.findInFilesRow(query: query)'
sabotage_view view-bundled 0 'let a = String(' '    localized: "k", table: "T",' \
    '    bundle: LocalizedBundle.bundle(for: locale), locale: locale' ')' \
    'let b = SearchText.findInFilesRow(query: q, bundle: bundle, locale: locale)'
sabotage_view view-exempt 0 '// process-language: an NSAlert worded by the system' \
    'let a = String(localized: "k", table: "T")'

# Chat code that logs message content (HYGIENE): a prompt, an item's text or an error interpolated into a log call in
# an App Chat source or in the transcript reader fails; counts, durations and log labels pass.
sabotage_chat_log() { # <name> <file under the copy> <expected text or "ok"> <lines...>
    local name="$1" file="$2" text="$3" dir="$work/$1"
    shift 3
    copy_tree "$dir"
    mkdir -p "$(dirname "$dir/$file")"
    printf '%s\n' "$@" > "$dir/$file"
    if [ "$text" = ok ]; then
        expect "$name" "$dir" 0 "check-app-sources: ok"
    else
        expect "$name" "$dir" 1 "ChatContentLog: $file:$text"
    fi
}
sabotage_chat_log chat-log-prompt App/ViewModels/Chat/ZZChatSabotage.swift "2 logs prompt" 'func f() {' \
    '    logger.debug("Chat: \(prompt, privacy: .public)")' '}'
sabotage_chat_log chat-log-item-text App/Views/Shared/ZZChatSabotageView.swift "2 logs item.text" 'func f() {' \
    '    services.logger.info(' '        "Chat: \(item.text)"' '    )' '}'
sabotage_chat_log chat-log-reader "$chat_package/ZZSabotage.swift" "1 logs error" \
    'func f() { logger.error("Chat transcript: \(error)") }'
sabotage_chat_log chat-log-counts App/ViewModels/Chat/ZZChatSabotage.swift ok \
    'func f() { logger.debug("Chat: \(items.count) items, \(error.logLabel, privacy: .public), \(elapsed) ms") }'

# A Settings view that makes a bare keyboard stop (AUDIT3 ST15): `.focusable()` outside SettingsFocusStop.swift fails;
# a comment that names it passes.
dir="$work/settings-focusable"
copy_tree "$dir"
printf '%s\n' 'import SwiftUI' 'let a = Text("x").focusable()' > "$dir/App/Views/Settings/ZZSabotage.swift"
expect "settings bare focusable" "$dir" 1 \
    "SettingsFocusStop: App/Views/Settings/ZZSabotage.swift:2 calls .focusable( (use .settingsFocusStop(label:))"
dir="$work/settings-focusable-comment"
copy_tree "$dir"
printf '%s\n' '// A bare .focusable() has no label.' > "$dir/App/Views/Settings/ZZComment.swift"
expect "settings focusable in a comment" "$dir" 0 "check-app-sources: ok"

# Activating Kite outside AppActivator (AUDIT3 item 8: the test host took the front): fails; a comment passes.
dir="$work/activation"
copy_tree "$dir"
printf '%s\n' 'import AppKit' 'func f() { NSApp.activate() }' > "$dir/App/Views/Shared/ZZActivate.swift"
expect "activation outside the activator" "$dir" 1 \
    "AppActivation: App/Views/Shared/ZZActivate.swift:2 calls NSApp.activate( (use AppActivator.activate())"
dir="$work/activation-regardless"
copy_tree "$dir"
printf '%s\n' 'func f() { window.orderFrontRegardless() }' > "$dir/App/Views/Shared/ZZRegardless.swift"
expect "order front regardless" "$dir" 1 "AppActivation: App/Views/Shared/ZZRegardless.swift:1 calls orderFrontRegardless"
dir="$work/activation-comment"
copy_tree "$dir"
printf '%s\n' '// Never NSApp.activate() here.' > "$dir/App/Views/Shared/ZZComment.swift"
expect "activation in a comment" "$dir" 0 "check-app-sources: ok"

# A package test showing a window itself (TESTHOSTSCREEN: it would open on the main screen) fails; through the kit's
# TestWindowScreen, or in a comment, it passes; App tests rely on the test host's placer, which must be started.
kit_tests=Packages/EditorKit/Tests/EditorKitTests
for call in 'window.orderFront(nil)' 'window.makeKeyAndOrderFront(nil)' 'window.orderFrontRegardless()'; do
    name=${call#window.}
    name=${name%%(*}
    dir="$work/test-window-$name"
    copy_tree "$dir"
    printf '%s\n' 'import AppKit' "func f(window: NSWindow) { $call }" > "$dir/$kit_tests/ZZShow.swift"
    expect "package test $name" "$dir" 1 \
        "TestWindowScreen: $kit_tests/ZZShow.swift:2 calls $name( (use TestWindowScreen.orderFront)"
done
dir="$work/test-window-helper"
copy_tree "$dir"
printf '%s\n' 'func f(window: NSWindow) { TestWindowScreen.orderFront(window) } // not window.orderFront(nil)' \
    > "$dir/$kit_tests/ZZShow.swift"
expect "package test through the helper" "$dir" 0 "check-app-sources: ok"
for tests in AppTests "$kit_tests"; do
    dir="$work/test-window-miniaturize-${tests%%/*}"
    copy_tree "$dir"
    printf '%s\n' 'import AppKit' 'func f(window: NSWindow) { window.miniaturize(nil) }' > "$dir/$tests/ZZMini.swift"
    expect "miniaturize in $tests" "$dir" 1 "TestWindowScreen: $tests/ZZMini.swift:2 calls miniaturize("
done
dir="$work/test-window-no-placer"
copy_tree "$dir"
sed -i '' 's/LiveCheckWindowPlacer.installForTestHost(/nothing(/' "$dir/App/KiteAppDelegate.swift"
expect "test host placer not started" "$dir" 1 \
    "TestWindowScreen: App/KiteAppDelegate.swift does not start the test host's window placer"

# A Vietnamese value that says "Folder" in an App catalog.
dir="$work/wording"
copy_tree "$dir"
catalog=$(find "$dir/App" -name '*.xcstrings' | LC_ALL=C sort | head -1)
python3 -I - "$catalog" << 'EOF'
import json, sys
path = sys.argv[1]
with open(path, encoding="utf-8") as handle:
    data = json.load(handle)
data["strings"]["sabotage key"] = {"localizations": {"vi": {"variations": {"plural": {
    "other": {"stringUnit": {"state": "translated", "value": "Mở Folder"}}}}}}}
with open(path, "w", encoding="utf-8") as handle:
    json.dump(data, handle, ensure_ascii=False)
EOF
expect "vietnamese folder" "$dir" 1 "VietnameseWording: $(basename "$catalog") sabotage key: Mở Folder"

# String Catalog completeness (RELCHECK item 7): a key without Vietnamese, a Vietnamese value still to review, an
# empty plural variation, an English unit marked new and a localization without units fail; a key not to translate,
# a stale key and a key that is its own English text pass.
sabotage_catalog() { # <name> <expected text or "ok"> <entry JSON>
    local dir="$work/$1" catalog
    copy_tree "$dir"
    catalog=$(find "$dir/App" -name '*.xcstrings' | LC_ALL=C sort | head -1)
    python3 -I -c '
import json, sys
path = sys.argv[1]
with open(path, encoding="utf-8") as handle:
    data = json.load(handle)
data["strings"]["sabotage key"] = json.loads(sys.argv[2])
with open(path, "w", encoding="utf-8") as handle:
    json.dump(data, handle, ensure_ascii=False)
' "$catalog" "$3"
    if [ "$2" = ok ]; then
        expect "$1" "$dir" 0 "check-app-sources: ok"
    else
        expect "$1" "$dir" 1 "CatalogCompleteness: $(basename "$catalog") sabotage key: $2"
    fi
}
sabotage_catalog catalog-no-vi "no vi" '{"localizations": {"en": {"stringUnit": {"state": "translated", "value": "Open"}}}}'
sabotage_catalog catalog-vi-review "vi is needs_review" \
    '{"localizations": {"vi": {"stringUnit": {"state": "needs_review", "value": "Mở"}}}}'
sabotage_catalog catalog-vi-empty-plural "vi is empty" '{"localizations": {"vi": {"variations": {"plural": {
    "one": {"stringUnit": {"state": "translated", "value": "Một"}},
    "other": {"stringUnit": {"state": "translated", "value": " "}}}}}}}'
sabotage_catalog catalog-en-new "en is new" '{"localizations": {
    "en": {"stringUnit": {"state": "new", "value": "Open"}},
    "vi": {"stringUnit": {"state": "translated", "value": "Mở"}}}}'
sabotage_catalog catalog-no-units "vi has no string unit" '{"localizations": {"vi": {}}}'
sabotage_catalog catalog-do-not-translate ok '{"shouldTranslate": false}'
sabotage_catalog catalog-stale ok '{"extractionState": "stale"}'
sabotage_catalog catalog-key-is-english ok \
    '{"localizations": {"vi": {"stringUnit": {"state": "translated", "value": "Mở"}}}}'

# AppFolders: a file flat in each layer, a folder at and over the limit, the composition root outside its folder.
dir="$work/app-folders"
copy_tree "$dir"
for layer in Models ViewModels Views Services; do
    printf 'struct ZZFlat {}\n' > "$dir/App/$layer/ZZFlat$layer.swift"
    expect "flat file in $layer" "$dir" 1 "AppFolders: App/$layer/ZZFlat$layer.swift lies directly in App/$layer/"
    rm "$dir/App/$layer/ZZFlat$layer.swift"
done
mkdir "$dir/App/Models/ZZFull"
for number in $(seq 40); do printf 'struct ZZ {}\n' > "$dir/App/Models/ZZFull/ZZ$number.swift"; done
expect "a folder at the limit" "$dir" 0 "check-app-sources: ok"
printf 'struct ZZ {}\n' > "$dir/App/Models/ZZFull/ZZ41.swift"
expect "a folder over the limit" "$dir" 1 "AppFolders: App/Models/ZZFull holds 41 Swift files, over 40"
rm "$dir/App/Models/ZZFull/ZZ41.swift"
printf 'extension AppEnvironment {}\n' > "$dir/App/AppEnvironment+ZZ.swift"
expect "composition outside its folder" "$dir" 1 "AppFolders: App/AppEnvironment+ZZ.swift belongs in App/Composition/"

# Too little to read: a nearly empty App/ and no catalogs.
mkdir -p "$work/small/App" "$work/small/Packages"
printf 'let a = 1\n' > "$work/small/App/A.swift"
expect "few sources (cursor)" "$work/small" 1 "CursorStackGuard: the guard must really read the sources"
expect "few sources (git)" "$work/small" 1 "GitChangesGuard: the guard must really read the sources"
expect "no catalogs" "$work/small" 1 "VietnameseWording: the guard must really read the catalogs"
expect "no catalogs (completeness)" "$work/small" 1 "CatalogCompleteness: the guard must really read the catalogs"
expect "no values" "$work/small" 1 "VietnameseWording: the guard must really read Vietnamese values"
expect "no localized functions" "$work/small" 1 "ViewLocale: the guard must really read the localized functions"
expect "no chat sources" "$work/small" 1 "ChatContentLog: the guard must really read the Chat sources"
expect "no chat log calls" "$work/small" 1 "ChatContentLog: the guard must really read the Chat log calls"
expect "no activator" "$work/small" 1 "AppActivation: the guard must really read App/Services/Window/AppActivator.swift"
expect "no feature folders" "$work/small" 1 \
    "AppFolders: the guard must really read the feature folders of App/Models"
expect "no settings views" "$work/small" 1 "SettingsFocusStop: the guard must really read the Settings views"
expect "no focus stops" "$work/small" 1 "SettingsFocusStop: the guard must really read the focus stops"
expect "no app tests" "$work/small" 1 "TestWindowScreen: the guard must really read the app tests"
expect "no package tests" "$work/small" 1 "TestWindowScreen: the guard must really read the package tests"
expect "no test window helpers" "$work/small" 1 \
    "TestWindowScreen: the guard must really read the kits' TestWindowScreen.swift"
expect "no test host placer" "$work/small" 1 "TestWindowScreen: the guard must really read App/Services/LiveCheck/"

# Catalogs under .build/ are not read.
dir="$work/build-catalog"
copy_tree "$dir"
mkdir -p "$dir/Packages/CoreKit/.build/x"
printf '{"strings":{"k":{"localizations":{"vi":{"stringUnit":{"value":"folder"}}}}}}' \
    > "$dir/Packages/CoreKit/.build/x/Built.xcstrings"
expect ".build catalog ignored" "$dir" 0 "check-app-sources: ok"

mkdir -p "$work/missing/App"
expect "missing Packages" "$work/missing" 2

if [ "$failures" -gt 0 ]; then
    echo "test-check-app-sources: $failures failure(s)"
    exit 1
fi
echo "test-check-app-sources: ok"
