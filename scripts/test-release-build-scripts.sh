#!/bin/bash
# Self-test of the release scripts (`make test-release-build-scripts`, part of `make test`; a few seconds, no build):
#   - scripts/install-app.sh with fake, ad-hoc signed app bundles in a fresh temporary folder: install into a missing
#     destination folder, replace an older copy, refuse while a process runs from the installed copy (a copy of
#     /bin/sleep, started and killed by this test), refuse a missing source app;
#   - scripts/build-number.py on temporary copies of project.yml: next = current + 1, write changes that one line only,
#     missing, invalid, duplicated or out-of-order numbers refused with the file unchanged.
# Never touches ~/Applications, /Applications, the repo's project.yml or build/. The temp folder (under $TMPDIR) is
# always removed. Exit status: 0 if every case passes, 1 otherwise.

set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo_dir=$(dirname "$script_dir")
install_app="$script_dir/install-app.sh"
build_number=(python3 -I "$script_dir/build-number.py")

work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-release-build-scripts: mktemp failed" >&2; exit 1; }
sleeper_pid=""
cleanup() {
    [ -n "$sleeper_pid" ] && kill "$sleeper_pid" 2>/dev/null
    rm -rf "$work"
}
trap cleanup EXIT

failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }
check() { # <name> <condition command...>
    local name=$1
    shift
    if "$@"; then pass "$name"; else fail "$name"; fi
}

# make_app <folder> <marker>: an ad-hoc signed bundle Kite.app whose executable is a copy of /bin/sleep and whose
# Resources/marker holds <marker>, so a test can tell which copy is installed.
make_app() {
    local app="$1/Kite.app"
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" || return 1
    cp /bin/sleep "$app/Contents/MacOS/Kite" || return 1
    printf '%s\n' "$2" > "$app/Contents/Resources/marker"
    cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key><string>Kite</string>
	<key>CFBundleIdentifier</key><string>com.example.release-script-test</string>
	<key>CFBundlePackageType</key><string>APPL</string>
</dict>
</plist>
PLIST
    codesign --force --sign - "$app" > /dev/null 2>&1
}

marker_is() { [ "$(cat "$1/Kite.app/Contents/Resources/marker" 2>/dev/null)" = "$2" ]; }
runs_from() { lsof -t -- "$1" > /dev/null 2>&1; }
no_leftovers() { [ -z "$(find "$1" -maxdepth 1 -name '.Kite.app.*' -print -quit)" ]; }

test_install() {
    local dest="$work/dest/Applications" status
    make_app "$work/src-v1" v1 || { fail "fake app v1 built"; return; }
    make_app "$work/src-v2" v2 || { fail "fake app v2 built"; return; }

    "$install_app" "$work/src-v1/Kite.app" "$dest" > "$work/install1.out" 2>&1
    status=$?
    check "install into a missing folder exits 0" test "$status" -eq 0
    check "install creates the folder and the app" marker_is "$dest" v1
    check "install prints the installed path" grep -q "installed $dest/Kite.app" "$work/install1.out"
    check "installed copy verifies" codesign --verify --deep --strict "$dest/Kite.app"

    "$install_app" "$work/src-v2/Kite.app" "$dest" > "$work/install2.out" 2>&1
    status=$?
    check "replacing an older copy exits 0" test "$status" -eq 0
    check "the older copy is replaced" marker_is "$dest" v2
    check "no temporary copies left after replacing" no_leftovers "$dest"

    "$dest/Kite.app/Contents/MacOS/Kite" 60 &
    sleeper_pid=$!
    # Bounded wait (at most 5 s) until the started process runs the copied executable, so the case cannot pass or
    # fail on the fork-before-exec window.
    local tries=0
    until runs_from "$dest/Kite.app/Contents/MacOS/Kite" || [ "$tries" -ge 50 ]; do
        sleep 0.1
        tries=$((tries + 1))
    done
    check "the test process runs from the installed copy" runs_from "$dest/Kite.app/Contents/MacOS/Kite"
    "$install_app" "$work/src-v1/Kite.app" "$dest" > "$work/install3.out" 2>&1
    status=$?
    kill "$sleeper_pid" 2>/dev/null
    wait "$sleeper_pid" 2>/dev/null
    sleeper_pid=""
    check "install refuses while the installed copy runs" test "$status" -ne 0
    check "the refusal names the running PID" grep -q "is running (PID" "$work/install3.out"
    check "the running copy stays untouched" marker_is "$dest" v2
    check "no temporary copies left after refusing" no_leftovers "$dest"

    "$install_app" "$work/missing/Kite.app" "$dest" > "$work/install4.out" 2>&1
    status=$?
    check "install refuses a missing source app" test "$status" -ne 0
    check "the refusal says to run make release" grep -q "run make release-build first" "$work/install4.out"
    check "the installed copy stays after a missing source" marker_is "$dest" v2
}

# yml <name> <content with \n escapes>: prints the path of a temp file with that content.
yml() { printf '%b' "$2" > "$work/$1.yml"; echo "$work/$1.yml"; }

refused_unchanged() { # <name> <file> <build-number.py arguments...>: refused (non-zero) and the file unchanged.
    local name=$1 file=$2 before
    shift 2
    before=$(shasum "$file")
    if "${build_number[@]}" "$@" > /dev/null 2>&1; then
        fail "$name" "exit 0"
    elif [ "$(shasum "$file")" != "$before" ]; then
        fail "$name" "file changed"
    else
        pass "$name"
    fi
}

refused_next() { # <name> <yml name> <content>
    local file
    file=$(yml "$2" "$3")
    refused_unchanged "$1" "$file" next "$file"
}

test_build_number() {
    local copy="$work/project.yml" original="$work/project.orig.yml" current next changed plain
    if ! cp "$repo_dir/project.yml" "$copy" || ! cp "$copy" "$original"; then fail "copy project.yml"; return; fi
    current=$("${build_number[@]}" current "$copy")
    next=$("${build_number[@]}" next "$copy")
    check "next is current + 1" test "$next" -eq $((current + 1))
    check "next leaves the file unchanged" cmp -s "$copy" "$original"
    check "write next exits 0" "${build_number[@]}" write "$copy" "$next"
    check "current reads the written number" test "$("${build_number[@]}" current "$copy")" -eq "$next"
    changed=$(diff "$original" "$copy" | grep -c '^[<>]')
    check "write changes exactly one line" test "$changed" -eq 2
    check "the changed line is CURRENT_PROJECT_VERSION, quoting kept" \
        grep -qx "        CURRENT_PROJECT_VERSION: \"$next\"" "$copy"
    refused_unchanged "write refuses a number that is not current + 1" "$copy" write "$copy" "$((next + 5))"
    refused_unchanged "write refuses rewriting the same number" "$copy" write "$copy" "$next"
    refused_unchanged "write refuses a non-integer" "$copy" write "$copy" "x"

    refused_next "missing number refused" missing 'settings:\n  MARKETING_VERSION: "1.0"\n'
    refused_next "non-integer refused" word '    CURRENT_PROJECT_VERSION: "abc"\n'
    refused_next "zero refused" zero '    CURRENT_PROJECT_VERSION: 0\n'
    refused_next "negative refused" negative '    CURRENT_PROJECT_VERSION: "-3"\n'
    refused_next "empty refused" empty '    CURRENT_PROJECT_VERSION:\n'
    refused_next "two numbers refused" twice '    CURRENT_PROJECT_VERSION: "1"\n    CURRENT_PROJECT_VERSION: "2"\n'
    refused_next "empty file refused" blank ''
    plain=$(yml plain '  CURRENT_PROJECT_VERSION: 41\n')
    check "unquoted number accepted" test "$("${build_number[@]}" next "$plain")" -eq 42
}

test_install
test_build_number

if [ "$failures" -eq 0 ]; then
    echo "test-release-build-scripts: all cases passed"
    exit 0
fi
echo "test-release-build-scripts: $failures case(s) failed"
exit 1
