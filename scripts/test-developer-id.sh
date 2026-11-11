#!/bin/bash
# Self-test of scripts/developer-id.sh (`make test-developer-id`, part of `make test`; a few seconds, no build, no
# network, no keychain):
#   - identity resolution from `security find-identity` output fixtures (invented names and team ids);
#   - argument checks of every command;
#   - sign + check on fake, ad-hoc signed bundles in a temporary folder: a nested helper and a nested framework with
#     the real layout (Versions/A, Current and binary symlinks) holding an executable and an .app, as Sparkle has;
#     signed inside-out, symlinks left alone, nested entitlements kept, the app's get-task-allow dropped, and check
#     refusing a nested item that still has get-task-allow;
#   - the notarize flow against stub `xcrun`, `spctl` and `security` commands put first on PATH, so nothing is ever
#     submitted to Apple: accepted and rejected submissions with a keychain profile, no profile refused.
# The temp folder (under $TMPDIR) is always removed. Exit status: 0 if every case passes, 1 otherwise.

# shellcheck disable=SC2329  # the predicates below are invoked indirectly, through check()
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
developer_id="$script_dir/developer-id.sh"

work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-developer-id: mktemp failed" >&2; exit 1; }
trap 'rm -rf "$work"' EXIT

failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }
check() { # <name> <condition command...>
    local name=$1
    shift
    if "$@"; then pass "$name"; else fail "$name"; fi
}

# run <expected status> <name> <developer-id.sh arguments...>: runs the script with the stubs first on PATH; its
# output (stdout and stderr) is left in $work/out.
run() {
    local expected=$1 name=$2 status
    shift 2
    PATH="$work/stubs:$PATH" "$developer_id" "$@" > "$work/out" 2>&1
    status=$?
    if [ "$status" -eq "$expected" ]; then pass "$name"; else fail "$name" "exit $status, expected $expected"; fi
}
out_has() { grep -q -- "$1" "$work/out"; }
out_is() { [ "$(cat "$work/out")" = "$1" ]; }

readonly HASH_A=1111111111111111111111111111111111111111
readonly HASH_A2=2222222222222222222222222222222222222222
readonly HASH_B=3333333333333333333333333333333333333333
readonly HASH_DEV=4444444444444444444444444444444444444444
readonly HASH_OLD=5555555555555555555555555555555555555555

write_fixtures() {
    cat > "$work/identities.txt" <<EOF
  1) $HASH_DEV "Apple Development: Example Person (AAAAAAAAAA)"
  2) $HASH_A "Developer ID Application: Example Studio (Kite) Ltd (AAAAAAAAAA)"
  3) $HASH_B "Developer ID Application: Other Example Lab (BBBBBBBBBB)"
  4) $HASH_A "Developer ID Application: Example Studio (Kite) Ltd (AAAAAAAAAA)"
  5) $HASH_OLD "Developer ID Application: Expired Example (CCCCCCCCCC)" (CSSMERR_TP_CERT_EXPIRED)
     5 valid identities found
EOF
    cat > "$work/two-same-team.txt" <<EOF
  1) $HASH_A "Developer ID Application: Example Studio (AAAAAAAAAA)"
  2) $HASH_A2 "Developer ID Application: Example Studio (AAAAAAAAAA)"
     2 valid identities found
EOF
}

parse() { # <expected status> <name> <fixture> <team id>
    PATH="$work/stubs:$PATH" "$developer_id" parse-identity --team-id "$4" < "$work/$3" > "$work/out" 2>&1
    local status=$?
    if [ "$status" -eq "$1" ]; then pass "$2"; else fail "$2" "exit $status, expected $1"; fi
}

test_parse_identity() {
    write_fixtures
    parse 0 "the team's Developer ID identity is found" identities.txt AAAAAAAAAA
    check "it prints only its hash, once" out_is "$HASH_A"
    parse 0 "another team's identity is found" identities.txt BBBBBBBBBB
    check "it prints that team's hash" out_is "$HASH_B"
    parse 1 "a team with only an expired identity is refused" identities.txt CCCCCCCCCC
    check "the refusal says no valid identity" out_has "no valid \"Developer ID Application\" identity"
    parse 1 "an unknown team is refused" identities.txt DDDDDDDDDD
    parse 1 "two valid identities of one team are refused" two-same-team.txt AAAAAAAAAA
    check "the refusal lists both hashes" grep -q "$HASH_A2" "$work/out"
    : > "$work/empty.txt"
    parse 1 "empty find-identity output is refused" empty.txt AAAAAAAAAA
    parse 2 "a lower-case team id is refused" identities.txt aaaaaaaaaa
    parse 2 "a short team id is refused" identities.txt AAAA
    parse 2 "an empty team id is refused" identities.txt ""
    check "the refusal names KITE_TEAM_ID" out_has KITE_TEAM_ID
}

# Stubs: security prints the fixture and logs its arguments; xcrun and spctl are driven by STUB_* variables.
write_stubs() {
    mkdir -p "$work/stubs"
    cat > "$work/stubs/security" <<EOF
#!/bin/bash
echo "security \$*" >> "$work/calls"
cat "$work/identities.txt"
EOF
    cat > "$work/stubs/spctl" <<EOF
#!/bin/bash
echo "spctl \$*" >> "$work/calls"
if [ "\${STUB_SPCTL:-reject}" = accept ]; then echo "accepted"; exit 0; fi
echo "rejected"; exit 3
EOF
    cat > "$work/stubs/xcrun" <<EOF
#!/bin/bash
echo "xcrun \$*" >> "$work/calls"
case "\$1 \$2" in
    "notarytool submit")
        cat <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>id</key><string>00000000-test-submission</string>
<key>status</key><string>\${STUB_STATUS:-Accepted}</string>
</dict></plist>
PLIST
        ;;
    "notarytool log") echo "stub notary log" ;;
    "stapler staple"|"stapler validate") echo "stub \$2 ok" ;;
    *) echo "unexpected xcrun \$*" >&2; exit 64 ;;
esac
EOF
    chmod +x "$work/stubs/security" "$work/stubs/spctl" "$work/stubs/xcrun"
}
calls_have() { grep -q -- "$1" "$work/calls" 2>/dev/null; }

test_identity_command() {
    rm -f "$work/calls"
    run 0 "identity resolves through security find-identity" identity --team-id AAAAAAAAAA
    check "identity prints the hash" out_is "$HASH_A"
    check "identity asks for valid code-signing identities" calls_have "security find-identity -v -p codesigning"
    rm -f "$work/calls"
    run 0 "identity with a keychain exits 0" identity --team-id BBBBBBBBBB --keychain "$work/ci.keychain-db"
    check "the keychain is passed to find-identity" calls_have "codesigning $work/ci.keychain-db"
}

# make_app <folder>: an ad-hoc signed Kite.app (executable: a copy of /bin/sleep) with a nested helper tool (a copy
# of /bin/echo, ad-hoc signed on its own) and the get-task-allow entitlement, as an ad-hoc Release build has.
make_app() {
    local app="$1/Kite.app"
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$app/Contents/Resources" || return 1
    cp /bin/sleep "$app/Contents/MacOS/Kite" && cp /bin/echo "$app/Contents/Helpers/kite-helper" || return 1
    cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key><string>Kite</string>
	<key>CFBundleIdentifier</key><string>com.example.developer-id-test</string>
	<key>CFBundlePackageType</key><string>APPL</string>
</dict>
</plist>
PLIST
    cat > "$work/get-task-allow.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>com.apple.security.get-task-allow</key><true/></dict></plist>
PLIST
    codesign --force --sign - "$app/Contents/Helpers/kite-helper" > /dev/null 2>&1 || return 1
    codesign --force --sign - --options runtime --entitlements "$work/get-task-allow.plist" "$app" > /dev/null 2>&1
}

write_plist() { # <file> <executable> <identifier> <package type>
    cat > "$1" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key><string>$2</string>
	<key>CFBundleIdentifier</key><string>$3</string>
	<key>CFBundlePackageType</key><string>$4</string>
</dict>
</plist>
PLIST
}

write_entitlements() { # <file> <entitlement key>
    cat > "$1" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>$2</key><true/></dict></plist>
PLIST
}

# add_framework <app>: Contents/Frameworks/Demo Kit.framework with the real layout (Versions/A, the Current, binary
# and Resources symlinks) holding a nested executable "Demo Tool" next to the binary (as Sparkle's Autoupdate) and a
# nested "Demo Updater.app" with its own entitlement (as Sparkle's Updater.app and XPC services), all ad-hoc signed
# inside-out first, as Xcode embeds them. Names have spaces on purpose.
add_framework() {
    local fw="$1/Contents/Frameworks/Demo Kit.framework" version updater
    version="$fw/Versions/A"
    updater="$version/Demo Updater.app"
    mkdir -p "$version/Resources" "$updater/Contents/MacOS" || return 1
    cp /bin/echo "$version/Demo Kit" && cp /bin/echo "$version/Demo Tool" || return 1
    cp /bin/sleep "$updater/Contents/MacOS/Demo Updater" || return 1
    write_plist "$version/Resources/Info.plist" "Demo Kit" com.example.demo-kit FMWK
    write_plist "$updater/Contents/Info.plist" "Demo Updater" com.example.demo-updater APPL
    ln -s A "$fw/Versions/Current" && ln -s "Versions/Current/Demo Kit" "$fw/Demo Kit" || return 1
    ln -s Versions/Current/Resources "$fw/Resources" || return 1
    write_entitlements "$work/updater.plist" com.example.updater-entitlement
    codesign --force --sign - "$version/Demo Tool" > /dev/null 2>&1 || return 1
    codesign --force --sign - --entitlements "$work/updater.plist" "$updater" > /dev/null 2>&1 || return 1
    codesign --force --sign - "$fw" > /dev/null 2>&1
}

has_entitlement() { codesign -d --entitlements - --xml "$1" 2>/dev/null | grep -q "$2"; }

test_nested_framework() {
    local app="$work/nested/Kite.app" fw version
    fw="$app/Contents/Frameworks/Demo Kit.framework"
    version="$fw/Versions/A"
    { make_app "$work/nested" && add_framework "$app" \
        && codesign --force --sign - --options runtime --entitlements "$work/get-task-allow.plist" "$app" \
            > /dev/null 2>&1; } || { fail "fake app with a nested framework built"; return; }
    run 0 "sign (nested framework) exits 0" sign "$app" --identity - --no-timestamp
    check "the framework's nested executable has the hardened runtime" has_runtime "$version/Demo Tool"
    check "the framework's nested app has the hardened runtime" has_runtime "$version/Demo Updater.app"
    check "the framework has the hardened runtime" has_runtime "$fw"
    check "the nested app keeps its own entitlement" \
        has_entitlement "$version/Demo Updater.app" com.example.updater-entitlement
    check "the app has no entitlements left" sh -c "! codesign -d --entitlements - --xml '$app' 2>/dev/null | grep -q key"
    check "Versions/Current is still a symlink" test -L "$fw/Versions/Current"
    check "the binary link is still a symlink" test -L "$fw/Demo Kit"
    check "the app with the framework verifies deep and strict" codesign --verify --deep --strict "$app"
    run 0 "check passes on the app with the framework" check "$app"
}

test_nested_get_task_allow() {
    local app="$work/debuggable/Kite.app" helper
    helper="$app/Contents/Helpers/kite-helper"
    { make_app "$work/debuggable" \
        && codesign --force --sign - --entitlements "$work/get-task-allow.plist" "$helper" > /dev/null 2>&1 \
        && codesign --force --sign - --options runtime "$app" > /dev/null 2>&1; } \
        || { fail "fake app with a debuggable helper built"; return; }
    run 0 "sign keeps a nested item's entitlements, get-task-allow too" sign "$app" --identity - --no-timestamp
    run 1 "check refuses a nested item that still has get-task-allow" check "$app"
    check "the refusal names the nested item" out_has "kite-helper still has the get-task-allow entitlement"
}

has_runtime() { codesign -dvv "$1" 2>&1 | grep -q '^CodeDirectory .*flags=.*runtime'; }
no_entitlements() { ! codesign -d --entitlements - --xml "$1" 2>/dev/null | grep -q get-task-allow; }

test_sign_and_check() {
    local app="$work/app/Kite.app"
    make_app "$work/app" || { fail "fake app built"; return; }
    run 1 "check refuses the ad-hoc build's get-task-allow" check "$app"
    check "the refusal names get-task-allow" out_has "get-task-allow"
    run 2 "sign without an app is refused" sign --identity -
    run 1 "sign refuses a missing app" sign "$work/missing/Kite.app" --identity -
    run 2 "sign with both --team-id and --identity is refused" sign "$app" --identity - --team-id AAAAAAAAAA
    run 2 "sign with an unknown option is refused" sign "$app" --identity - --deep
    run 2 "sign with an empty team id is refused" sign "$app" --team-id ""
    run 1 "sign refuses a team without an identity" sign "$app" --team-id DDDDDDDDDD
    run 0 "sign (ad hoc, no timestamp) exits 0" sign "$app" --identity - --no-timestamp
    check "the nested helper has the hardened runtime" has_runtime "$app/Contents/Helpers/kite-helper"
    check "the app has the hardened runtime" has_runtime "$app"
    check "get-task-allow is dropped" no_entitlements "$app"
    check "the signed app verifies deep and strict" codesign --verify --deep --strict "$app"
    run 0 "check passes on the re-signed app (spctl rejecting)" check "$app"
    check "check prints the spctl result" out_has "spctl --assess: rejected"
    check "check says the rejection is expected" out_has "until it is notarized (expected here)"
    run 1 "check --developer-id refuses an ad-hoc signature" check "$app" --developer-id
    run 1 "check --notarized fails while spctl rejects" check "$app" --notarized
    STUB_SPCTL=accept run 0 "check --notarized passes when spctl accepts" check "$app" --notarized
    run 2 "check without an app is refused" check
}

test_notarize() {
    local app="$work/app/Kite.app" out="$work/dist/Kite-test.zip"
    run 2 "notarize without a keychain profile is refused" notarize "$app" "$out"
    check "the refusal names --keychain-profile" out_has "keychain-profile"
    run 2 "notarize with an empty profile is refused" notarize "$app" "$out" --keychain-profile ""
    run 2 "notarize to a non-zip output is refused" notarize "$app" "$work/dist/Kite.tar" --keychain-profile p
    run 2 "notarize without an output is refused" notarize "$app" --keychain-profile p

    rm -f "$work/calls"
    STUB_STATUS=Invalid run 1 "a rejected submission fails" notarize "$app" "$out" --keychain-profile test-profile
    check "Apple's log is printed for the submission id" calls_have "notarytool log 00000000-test-submission"
    check "nothing is stapled after a rejection" test "$(grep -c stapler "$work/calls")" -eq 0
    check "no output zip after a rejection" test ! -e "$out"

    rm -f "$work/calls"
    STUB_SPCTL=accept run 0 "an accepted submission with a profile exits 0" \
        notarize "$app" "$out" --keychain-profile test-profile
    check "the profile is passed to notarytool" calls_have "submit .*submit.zip --keychain-profile test-profile --wait"
    check "the app is stapled and validated" calls_have "stapler validate $app"
    check "the output zip holds Kite.app" sh -c "unzip -l '$out' | grep -q ' Kite.app/Contents/Info.plist$'"
    check "the output is reported" out_has "notarized $out"

    STUB_SPCTL=reject run 1 "a stapled app that spctl rejects fails" notarize "$app" "$out" --keychain-profile p
}

run 2 "no command is refused"
run 2 "an unknown command is refused" frobnicate
write_stubs
test_parse_identity
test_identity_command
test_sign_and_check
test_nested_framework
test_nested_get_task_allow
test_notarize

if [ "$failures" -eq 0 ]; then
    echo "test-developer-id: all cases passed"
    exit 0
fi
echo "test-developer-id: $failures case(s) failed"
exit 1
