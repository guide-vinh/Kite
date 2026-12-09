#!/bin/bash
# Self-test of the RELCHECK release scripts (`make test-dist-scripts`, part of `make test`; seconds, no build, no
# network, no keychain, no window):
#   - scripts/ed25519-verify.py: RFC 8032 test vector 1 (and its secret signs to the same signature with the test
#     signer below, so the signer is checked too), a CryptoKit-made fixture (Curve25519.Signing, made once by hand),
#     a changed file, a wrong key, malformed base64, bad arguments;
#   - scripts/gate-record.sh on a temporary repo (KITE_GATE_BUILD_DIR): the record of HEAD; none; a failing record;
#     a record whose sha line names another commit; the parent's record with a version/build-only project.yml commit
#     since (accepted), with another project.yml line, with another file (refused); a ref that is not a commit;
#   - scripts/release-checks.sh with stubs first on PATH (syspolicy_check, spctl, hdiutil, vtool, codesign; real
#     ditto, xattr, file and PlistBuddy) on a fake app (a tiny sleeper program built with cc): all checks pass, notarized and not
#     (no syspolicy_check or spctl then); the quarantine reaches the extracted app; minos above 14.0 refused, the
#     LC_VERSION_MIN_MACOSX form read; version and build mismatches between app, item and disk image refused; the
#     previous app's Team ID and SUPublicEDKey compared (skipped without one); syspolicy_check and spctl refusals;
#     the image detached; real vtool refuses the sleeper (built for this macOS, newer than 14.0);
#   - scripts/smoke-launch.sh with stubs (open: starts the sleeper the way Launch Services would, with the
#     --env values; osascript: the window count; log): passes; an early exit, no window, a new crash report, a dyld
#     line in the output or in the log fail; the throwaway HOME is passed; the started process is gone afterwards;
#   - scripts/feed-probe.sh with a curl stub (a fake web folder; a URL can answer once with an older feed) and the
#     check-zip stubs: passes with the legacy feed; a feed still on the old version is retried, then refused; a
#     missing feed, a length mismatch, a wrong key, a missing enclosure, a zip with an AppleDouble entry, a legacy
#     feed on another version and a dead legacy enclosure are refused.
# Every name, key and URL here is invented. The temp folder is always removed. Exit status: 0 if every case passes.

# shellcheck disable=SC2329,SC2016  # predicates are invoked through check(); stub bodies are single-quoted on purpose
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
real_git=$(command -v git) || { echo "test-release-checks: git not found" >&2; exit 1; }

work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-release-checks: mktemp failed" >&2; exit 1; }
started_pids=()
# shellcheck disable=SC2317 # invoked through the EXIT trap
cleanup() {
    local pid
    for pid in ${started_pids[@]+"${started_pids[@]}"}; do kill -KILL "$pid" 2> /dev/null; done
    rm -rf "$work"
}
trap cleanup EXIT
export GIT_CONFIG_GLOBAL="$work/gitconfig" GIT_CONFIG_NOSYSTEM=1
printf '[user]\n\tname = Test\n\temail = test@example.invalid\n[init]\n\tdefaultBranch = main\n' > "$GIT_CONFIG_GLOBAL"

failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }
check() { # <name> <condition command...>
    local name=$1
    shift
    if "$@"; then pass "$name"; else fail "$name"; fi
}
out_has() { grep -qF -- "$1" "$work/out"; }
out_lacks() { ! out_has "$1"; }
calls_have() { grep -qE -- "$1" "$work/calls" 2> /dev/null; }
calls_lack() { ! calls_have "$1"; }

# run <expected status> <name> <command...>: stubs first on PATH; output in $work/out, calls in $work/calls.
run() {
    local expected=$1 name=$2 status
    shift 2
    rm -f "$work/calls"
    PATH="$work/stubs:$PATH" "$@" > "$work/out" 2>&1
    status=$?
    if [ "$status" -eq "$expected" ]; then pass "$name"; else fail "$name" "exit $status, expected $expected"; fi
}

stub() { # <name> <body>
    printf '#!/bin/bash\necho "%s $*" >> "%s/calls"\n%s\n' "$1" "$work" "$2" > "$work/stubs/$1"
    chmod +x "$work/stubs/$1"
}

# ---------------------------------------------------------------------------------------------------------------
# ed25519-verify.py
readonly RFC_SECRET=9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60
readonly RFC_PUBLIC=d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a
readonly RFC_SIGNATURE=e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e06522490155\
5fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b
# Made once with CryptoKit (Curve25519.Signing.PrivateKey().signature(for:)) over the bytes "Kite RELCHECK fixture\n".
readonly KIT_PUBLIC=gp4penJ5eL/+Ayz5X2YiO0jKp4S9IZeB8+b8DXRUccM=
readonly KIT_SIGNATURE=pM2t+dWSoQq/dDb5LQb1mrKXr30yYqY551rSL6i38EP9yBd1Hdy4oaUJNgzxD1ktxxT3mHT8nIIOsRajBeYiBw==

hex_b64() { xxd -r -p <<< "$1" | base64; }

# The test signer (RFC 8032 5.1.6) on the verifier's own curve arithmetic: sign.py <secret hex> <file> prints the
# public key and the signature, base64, one per line.
cat > "$work/sign.py" <<'EOF'
import base64, hashlib, importlib.util, sys
spec = importlib.util.spec_from_file_location("verifier", sys.argv[1])
v = importlib.util.module_from_spec(spec)
spec.loader.exec_module(v)
def compress(point):
    z = v.inverse(point[2])
    x, y = point[0] * z % v.FIELD, point[1] * z % v.FIELD
    return (y | ((x & 1) << 255)).to_bytes(32, "little")
def h(data):
    return int.from_bytes(hashlib.sha512(data).digest(), "little") % v.ORDER
digest = hashlib.sha512(bytes.fromhex(sys.argv[2])).digest()
a = int.from_bytes(digest[:32], "little") & ((1 << 254) - 8) | (1 << 254)
public = compress(v.point_multiply(a, v.BASE))
message = open(sys.argv[3], "rb").read()
r = int.from_bytes(hashlib.sha512(digest[32:] + message).digest(), "little") % v.ORDER
encoded_r = compress(v.point_multiply(r, v.BASE))
s = (r + h(encoded_r + public + message) * a) % v.ORDER
print(base64.b64encode(public).decode())
print(base64.b64encode(encoded_r + s.to_bytes(32, "little")).decode())
EOF
sign() { python3 -I -B "$work/sign.py" "$script_dir/ed25519-verify.py" "$@"; }
verify() { python3 -I "$script_dir/ed25519-verify.py" "$@"; }

test_ed25519() {
    : > "$work/empty"
    printf 'Kite RELCHECK fixture\n' > "$work/fixture"
    run 0 "ed25519: RFC 8032 test 1 verifies" verify "$(hex_b64 $RFC_PUBLIC)" "$(hex_b64 $RFC_SIGNATURE)" "$work/empty"
    check "ed25519: it says valid" out_has "ed25519-verify: valid"
    printf 'x' > "$work/changed"
    run 1 "ed25519: RFC 8032 test 1 fails on another message" verify "$(hex_b64 $RFC_PUBLIC)" "$(hex_b64 $RFC_SIGNATURE)" "$work/changed"
    check "ed25519: the test signer reproduces RFC 8032 test 1" \
        test "$(sign $RFC_SECRET "$work/empty" | tr '\n' ' ')" = "$(hex_b64 $RFC_PUBLIC) $(hex_b64 $RFC_SIGNATURE) "
    run 0 "ed25519: a CryptoKit signature verifies" verify "$KIT_PUBLIC" "$KIT_SIGNATURE" "$work/fixture"
    printf 'Kite RELCHECK fixture!\n' > "$work/fixture-changed"
    run 1 "ed25519: the CryptoKit signature fails on a changed file" verify "$KIT_PUBLIC" "$KIT_SIGNATURE" "$work/fixture-changed"
    run 1 "ed25519: a wrong key fails" verify "$(hex_b64 $RFC_PUBLIC)" "$KIT_SIGNATURE" "$work/fixture"
    run 1 "ed25519: malformed base64 fails" verify "not base64!" "$KIT_SIGNATURE" "$work/fixture"
    run 1 "ed25519: a short signature fails" verify "$KIT_PUBLIC" "$(printf 'short' | base64)" "$work/fixture"
    run 2 "ed25519: a missing file is a usage error" verify "$KIT_PUBLIC" "$KIT_SIGNATURE" "$work/nothing"
    run 2 "ed25519: two arguments are refused" verify "$KIT_PUBLIC" "$KIT_SIGNATURE"
}

# ---------------------------------------------------------------------------------------------------------------
# gate-record.sh
gate_repo="$work/gate-repo"
gate_record() { # <ref> [<exit>] [<sha line>]
    local sha
    sha=$("$real_git" -C "$gate_repo" rev-parse "$1")
    mkdir -p "$work/gate/gate-results"
    printf 'sha: %s\nexit: %s\n' "${3:-$sha}" "${2:-0}" > "$work/gate/gate-results/$sha.txt"
}
new_gate_repo() {
    rm -rf "$gate_repo" "$work/gate"
    mkdir -p "$gate_repo"
    printf 'targets:\n  Kite:\n    settings:\n      base:\n        MARKETING_VERSION: "0.1.0"\n        CURRENT_PROJECT_VERSION: "2"\n        OTHER: "a"\n' \
        > "$gate_repo/project.yml"
    "$real_git" -C "$gate_repo" init --quiet && "$real_git" -C "$gate_repo" add project.yml \
        && "$real_git" -C "$gate_repo" commit --quiet -m init
}
gate() { KITE_GATE_BUILD_DIR="$work/gate" run "$@"; }
commit_yml() { # <sed expression> <message>
    sed -i '' "$1" "$gate_repo/project.yml" && "$real_git" -C "$gate_repo" commit --quiet -am "$2"
}

test_gate_record() {
    local head
    new_gate_repo; gate_record HEAD
    head=$("$real_git" -C "$gate_repo" rev-parse HEAD)
    gate 0 "gate: the record of HEAD is accepted" "$script_dir/gate-record.sh" "$gate_repo"
    check "gate: it prints the record's path" out_has "$work/gate/gate-results/$head.txt"
    new_gate_repo
    gate 1 "gate: no record is refused" "$script_dir/gate-record.sh" "$gate_repo"
    check "gate: the refusal says how to gate" out_has "run scripts/gate-local.sh"
    new_gate_repo; gate_record HEAD 1
    gate 1 "gate: a failing record is refused" "$script_dir/gate-record.sh" "$gate_repo"
    check "gate: the failing record is named" out_has "not a passing record (exit: 1)"
    new_gate_repo; gate_record HEAD 0 0000000000000000000000000000000000000000
    gate 1 "gate: a record naming another sha is refused" "$script_dir/gate-record.sh" "$gate_repo"
    new_gate_repo; gate_record HEAD
    commit_yml 's/"0.1.0"/"0.1.1"/; s/"2"/"3"/' "chore(release): Kite 0.1.1 (build 3)"
    gate 0 "gate: the parent's record covers a version/build-only release commit" "$script_dir/gate-record.sh" "$gate_repo"
    check "gate: it says why the parent's record counts" out_has "only release bookkeeping"
    commit_yml 's/OTHER: "a"/OTHER: "b"/' "other setting"
    gate 1 "gate: another project.yml line since the record is refused" "$script_dir/gate-record.sh" "$gate_repo"
    check "gate: that refusal names project.yml" out_has "project.yml changed beyond"
    new_gate_repo; gate_record HEAD
    echo code > "$gate_repo/a.swift" && "$real_git" -C "$gate_repo" add a.swift && "$real_git" -C "$gate_repo" commit --quiet -m code
    gate 1 "gate: another file since the record is refused" "$script_dir/gate-record.sh" "$gate_repo"
    check "gate: that refusal names the file" out_has "a.swift"
    gate 0 "gate: an explicit ref with a record is accepted" "$script_dir/gate-record.sh" "$gate_repo" HEAD~1
    gate 2 "gate: a ref that is not a commit is a usage error" "$script_dir/gate-record.sh" "$gate_repo" nothing
}

# ---------------------------------------------------------------------------------------------------------------
# release-checks.sh
plist_file() { # <app> <version> <build> <key>
    mkdir -p "$1/Contents/MacOS"
    cat > "$1/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Kite</string>
<key>CFBundleShortVersionString</key><string>$2</string>
<key>CFBundleVersion</key><string>$3</string>
<key>SUPublicEDKey</key><string>$4</string>
</dict></plist>
EOF
}
# The fake app's executable: a tiny program built here (a copy of a system binary such as /bin/sleep is killed by
# macOS launch constraints when it runs from another path). It sleeps argv[1] seconds (default 30).
make_sleeper() {
    printf '#include <stdlib.h>\n#include <unistd.h>\nint main(int c, char **v) { sleep(c > 1 ? atoi(v[1]) : 30); return 0; }\n' \
        | cc -x c -o "$work/sleeper" - || { echo "test-release-checks: cc could not build the fake executable" >&2; exit 1; }
}
fake_app() { # <folder> <version> <build> <key> <team>: the app (the sleeper) and its zip next to it
    rm -rf "$1" && mkdir -p "$1"
    plist_file "$1/Kite.app" "$2" "$3" "$4"
    cp "$work/sleeper" "$1/Kite.app/Contents/MacOS/Kite"
    echo "$5" > "$1/Kite.app/Contents/team"
    ditto -c -k --norsrc --noextattr --noqtn --keepParent "$1/Kite.app" "$1/Kite.zip"
}
item_file() { # <version> <build>
    printf '<item>\n    <sparkle:version>%s</sparkle:version>\n    <sparkle:shortVersionString>%s</sparkle:shortVersionString>\n</item>\n' \
        "$2" "$1" > "$work/item.xml"
}

write_package_stubs() {
    mkdir -p "$work/stubs"
    stub syspolicy_check '[ -z "${STUB_SYSPOLICY_FAIL:-}" ] || exit 1
[ -n "$(xattr -p com.apple.quarantine "$2" 2> /dev/null)" ] || [ "${2#*/mount/}" != "$2" ] || { echo "not quarantined" >&2; exit 3; }'
    stub spctl '[ -z "${STUB_SPCTL_FAIL:-}" ] || exit 3; echo accepted'
    stub codesign 'case "$1" in
    -dvv) echo "TeamIdentifier=$(cat "$2/Contents/team")" >&2 ;;
esac
exit 0'
    stub vtool 'if [ -n "${STUB_OLD_LOAD_COMMAND:-}" ]; then
    printf "%s (architecture x86_64):\nLoad command 8\n      cmd LC_VERSION_MIN_MACOSX\n  cmdsize 16\n  version 10.13\n      sdk 26.2\n" "$2"
fi
printf "%s (architecture arm64):\nLoad command 11\n      cmd LC_BUILD_VERSION\n platform MACOS\n    minos %s\n      sdk 27.2\n     tool LD\n  version 27106.1\n" "$2" "${STUB_MINOS:-14.0}"'
    # attach: the mount point gets a copy of the app in STUB_DMG_APP; detach removes it.
    stub hdiutil 'case "$1" in
    attach) while [ $# -gt 1 ]; do [ "$1" = -mountpoint ] && mount=$2; shift; done
            cp -R "$STUB_DMG_APP" "$mount/" ;;
    detach) rm -rf "${@: -1}"/*.app ;;
esac'
    guard_stubs
}

package() { # <expected> <name> [extra arguments...]: release-checks.sh package on $work/new
    local expected=$1 name=$2
    shift 2
    STUB_DMG_APP="${STUB_DMG_APP:-$work/new/Kite.app}" run "$expected" "$name" "$script_dir/release-checks.sh" package \
        "$work/new/Kite.zip" "$work/new/Kite.dmg" --item "$work/item.xml" --version 1.2.0 --build 7 "$@"
}

test_release_checks() {
    write_package_stubs
    fake_app "$work/new" 1.2.0 7 key-one TEAMAAAAAA
    fake_app "$work/old" 1.1.0 6 key-one TEAMAAAAAA
    fake_app "$work/other-team" 1.1.0 6 key-one TEAMBBBBBB
    fake_app "$work/other-key" 1.1.0 6 key-two TEAMAAAAAA
    fake_app "$work/dmg-old" 1.2.0 6 key-one TEAMAAAAAA
    echo image > "$work/new/Kite.dmg"
    item_file 1.2.0 7
    package 0 "package: a notarized release passes" --previous-app "$work/old/Kite.app" --notarized
    check "package: syspolicy_check ran on the zip's app and on the image's app" \
        test "$(grep -c '^syspolicy_check distribution' "$work/calls")" -eq 2
    check "package: spctl assessed a quarantined copy of the image" \
        calls_have '^spctl -a -t open --context context:primary-signature -v .*/Kite.dmg$'
    check "package: the image copy is not the original" calls_lack "^spctl .* $work/new/Kite.dmg$"
    check "package: the image was detached" calls_have '^hdiutil detach -quiet '
    check "package: the image was attached read-only without Finder" \
        calls_have '^hdiutil attach -readonly -nobrowse -noautoopen -mountpoint '
    check "package: it reports the previous release check" out_has "same Team ID and SUPublicEDKey"
    check "package: it never prints the Team ID" out_lacks "TEAMAAAAAA"
    check "package: it says every check passed" out_has "package checks passed for Kite.zip and Kite.dmg"
    package 0 "package: a dry run passes without notarization"
    check "package: a dry run runs no syspolicy_check" calls_lack '^syspolicy_check'
    check "package: a dry run runs no spctl" calls_lack '^spctl'
    check "package: a dry run says the Gatekeeper checks are skipped" out_has "syspolicy_check skipped (dry run: not notarized)"
    check "package: without a previous app the comparison is skipped" out_has "previous release: skipped"
    STUB_MINOS=15.0 package 1 "package: a Mach-O that needs macOS 15 is refused"
    check "package: that refusal names the file and its minos" out_has "Contents/MacOS/Kite: minos 15.0"
    STUB_OLD_LOAD_COMMAND=1 package 0 "package: the LC_VERSION_MIN_MACOSX form (10.13) passes"
    STUB_MINOS=14.0.1 package 1 "package: minos 14.0.1 is newer than 14.0"
    item_file 1.2.0 8
    package 1 "package: an item build that is not the app's CFBundleVersion is refused"
    check "package: that refusal names sparkle:version" out_has "sparkle:version is '8'"
    item_file 1.2.1 7
    package 1 "package: an item version that is not the release's is refused"
    item_file 1.2.0 7
    run 1 "package: an app build that is not --build is refused" "$script_dir/release-checks.sh" package \
        "$work/new/Kite.zip" "$work/new/Kite.dmg" --item "$work/item.xml" --version 1.2.0 --build 9
    package 1 "package: another Team ID than the previous release's is refused" --previous-app "$work/other-team/Kite.app"
    check "package: that refusal names the Team ID" out_has "Team ID differs from the previous release's"
    check "package: that refusal prints no Team ID" out_lacks "TEAMBBBBBB"
    package 1 "package: another SUPublicEDKey than the previous release's is refused" --previous-app "$work/other-key/Kite.app"
    check "package: that refusal names the key" out_has "SUPublicEDKey differs"
    package 1 "package: a missing previous app is refused" --previous-app "$work/nowhere/Kite.app"
    STUB_SYSPOLICY_FAIL=1 package 1 "package: a syspolicy_check refusal fails" --notarized
    STUB_SPCTL_FAIL=1 package 1 "package: an spctl refusal of the image fails" --notarized
    check "package: the spctl refusal names the image" out_has "spctl rejects the quarantined disk image"
    STUB_DMG_APP="$work/dmg-old/Kite.app" package 1 "package: an image whose app is another build is refused"
    check "package: that refusal says so" out_has "is not the zip's version and build"
    check "package: the image is detached after a failure too" calls_have '^hdiutil detach -quiet '
    run 2 "package: missing arguments are a usage error" "$script_dir/release-checks.sh" package "$work/new/Kite.zip"
    run 2 "package: an unknown command is a usage error" "$script_dir/release-checks.sh" bogus
    rm -rf "$work/stubs/vtool"
    run 1 "minos: real vtool refuses the sleeper (built for this macOS)" "$script_dir/release-checks.sh" minos "$work/new/Kite.app"
    check "minos: that refusal names the minos" out_has "Contents/MacOS/Kite: minos "
}

# ---------------------------------------------------------------------------------------------------------------
# smoke-launch.sh
write_smoke_stubs() {
    # open: like Launch Services, starts the app's executable (the sleeper: STUB_SLEEP seconds) in the
    # background with the --env values, its output into --stdout; STUB_OUTPUT is written there, STUB_CRASH makes a
    # crash report appear in the crash folder.
    stub open 'envs=() out=/dev/null
while [ $# -gt 1 ]; do
    case "$1" in --env) envs+=("$2"); shift ;; --stdout) out=$2; shift ;; --stderr) shift ;; esac
    shift
done
[ -z "${STUB_OUTPUT:-}" ] || echo "$STUB_OUTPUT" >> "$out"
[ -z "${STUB_CRASH:-}" ] || touch "$KITE_SMOKE_CRASH_DIR/Kite-2026-12-03-000000.ips"
env "${envs[@]}" "$1/Contents/MacOS/Kite" "${STUB_SLEEP:-30}" >> "$out" 2>&1 < /dev/null &
echo "$!" > "'"$work"'/smoke-pid"'
    stub osascript 'echo "${STUB_WINDOWS:-1}"'
    stub log '[ -z "${STUB_LOG:-}" ] || echo "$STUB_LOG"'
    guard_stubs
}

smoke() { # <expected> <name>
    rm -f "$work/smoke-pid"
    rm -rf "$work/crash" && mkdir -p "$work/crash"
    KITE_SMOKE_SECONDS=2 KITE_SMOKE_CRASH_DIR="$work/crash" run "$1" "$2" "$script_dir/smoke-launch.sh" "$work/new/Kite.zip"
    [ ! -f "$work/smoke-pid" ] || started_pids+=("$(cat "$work/smoke-pid")")
}
smoke_process_gone() { [ -f "$work/smoke-pid" ] && ! kill -0 "$(cat "$work/smoke-pid")" 2> /dev/null; }

test_smoke_launch() {
    write_smoke_stubs
    smoke 0 "smoke: a live app with a window passes"
    check "smoke: it says what passed" out_has "passed: alive after 2s, 1 window(s), no crash report, no dyld error"
    check "smoke: it opens a new instance through Launch Services" calls_have '^open -n -F '
    check "smoke: it passes a throwaway HOME" calls_have '--env HOME=/.*/home --env CFFIXED_USER_HOME=/.*/home '
    check "smoke: the throwaway HOME is not the real one" calls_lack "--env HOME=$HOME "
    check "smoke: it asked osascript (JavaScript) for windows" calls_have '^osascript -l JavaScript -e ObjC.import'
    # The script is several lines; its last line "}" is followed by the PID argument in the call log.
    check "smoke: it counted the windows of the started PID" calls_have "^\\} $(cat "$work/smoke-pid")\$"
    check "smoke: it read the log of that PID" calls_have "processID == $(cat "$work/smoke-pid")"
    check "smoke: the started process is gone afterwards" smoke_process_gone
    # The sleeper lives 1 s: long enough for the launch to find its PID (a 0 s one can be gone before `ps` sees it, and
    # the script then fails as "no process", which the hosted runner did every time), short of the 2 s watch.
    STUB_SLEEP=1 smoke 1 "smoke: an app that exits fails"
    check "smoke: that failure says it exited" out_has "the app exited within 2s"
    STUB_WINDOWS=0 smoke 1 "smoke: an app without a window fails"
    check "smoke: that failure says no window" out_has "the app showed no window within 2s"
    check "smoke: the windowless process is gone afterwards" smoke_process_gone
    STUB_CRASH=1 smoke 1 "smoke: a new crash report fails"
    check "smoke: that failure names the report" out_has "Kite-2026-12-03-000000.ips"
    STUB_OUTPUT='dyld[123]: Library not loaded: @rpath/Missing.framework/Missing' smoke 1 "smoke: a dyld line in the output fails"
    check "smoke: that failure quotes the line" out_has "Library not loaded"
    STUB_LOG='Kite: (dyld) Symbol not found: _something' smoke 1 "smoke: a dyld line in the log fails"
    run 2 "smoke: no zip is a usage error" "$script_dir/smoke-launch.sh"
    KITE_SMOKE_SECONDS=0 run 2 "smoke: zero seconds is refused" "$script_dir/smoke-launch.sh" "$work/new/Kite.zip"
}

# ---------------------------------------------------------------------------------------------------------------
# feed-probe.sh
readonly FEED_URL=https://example.invalid/latest/appcast.xml
readonly ZIP_URL=https://example.invalid/download/v1.2.0/Kite-1.2.0-macOS.zip
readonly LEGACY_URL=https://example.invalid/legacy/appcast.xml
readonly LEGACY_ZIP_URL=https://example.invalid/legacy/v0.1.7/Kite-0.1.7.zip
readonly TEST_SECRET=0101010101010101010101010101010101010101010101010101010101010101

web_path() { echo "$work/web/$(tr '/:' '__' <<< "$1")"; }
serve() { mkdir -p "$work/web" && cp "$2" "$(web_path "$1")"; } # <url> <file>
feed_with() { # <out> <version> <build> <url> <length> <signature>
    printf '<?xml version="1.0"?>\n<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"><channel>\n<item><sparkle:version>%s</sparkle:version><sparkle:shortVersionString>%s</sparkle:shortVersionString><enclosure url="%s" length="%s" sparkle:edSignature="%s"/></item>\n</channel></rss>\n' \
        "$3" "$2" "$4" "$5" "$6" > "$1"
}

write_probe_stubs() {
    # curl: answers from the web folder (a "<file>.first" answers once before "<file>"), 404 otherwise.
    stub curl 'out=/dev/null head=0
while [ $# -gt 0 ]; do
    case "$1" in -o) out=$2; shift ;; -w|--max-time) shift ;; -I) head=1 ;; -*) ;; *) url=$1 ;; esac
    shift
done
file="'"$work"'/web/$(tr "/:" "__" <<< "$url")"
[ -f "$file.first" ] && { mv "$file.first" "'"$work"'/served-once"; file="'"$work"'/served-once"; }
[ -f "$file" ] || { printf 404; exit 0; }
[ "$head" -eq 1 ] || cp "$file" "$out"
printf 200'
    stub spctl 'echo accepted'
    stub xcrun 'echo ok'
    stub codesign 'exit 0'
    guard_stubs
}

probe() { # <expected> <name> [extra arguments...]
    local expected=$1 name=$2
    shift 2
    KITE_PROBE_ATTEMPTS=2 KITE_PROBE_DELAY=0 run "$expected" "$name" "$script_dir/feed-probe.sh" \
        --feed-url "$FEED_URL" --version 1.2.0 --build 7 --public-key "$public" "$@"
}
legacy_args=(--legacy-feed-url "$LEGACY_URL" --legacy-version 0.1.7)

publish_fixture() { # <zip>: the zip, its signature and the feed in the fake web
    local keys length
    keys=$(sign "$TEST_SECRET" "$1")
    public=$(sed -n 1p <<< "$keys")
    signature=$(sed -n 2p <<< "$keys")
    length=$(stat -f %z "$1")
    rm -rf "$work/web"
    serve "$ZIP_URL" "$1"
    feed_with "$work/feed.xml" 1.2.0 7 "$ZIP_URL" "$length" "$signature" && serve "$FEED_URL" "$work/feed.xml"
    feed_with "$work/legacy.xml" 0.1.7 10 "$LEGACY_ZIP_URL" 1 c2ln && serve "$LEGACY_URL" "$work/legacy.xml"
    serve "$LEGACY_ZIP_URL" "$1"
}

test_feed_probe() {
    local zip="$work/new/Kite.zip" length
    write_probe_stubs
    publish_fixture "$zip"
    probe 0 "probe: a published release passes, with the legacy feed" "${legacy_args[@]}"
    check "probe: it reports the feed" out_has "feed: HTTP 200; its latest item is 1.2.0 (build 7)"
    check "probe: it reports the signature" out_has "signature: the download verifies"
    check "probe: it ran the zip check" out_has "zip check passed"
    check "probe: it reports the legacy enclosure" out_has "legacy feed: HTTP 200; its 0.1.7 enclosure answers 200"
    check "probe: the legacy enclosure is probed with HEAD" calls_have "^curl .* -I -L .*$LEGACY_ZIP_URL\$"
    feed_with "$(web_path "$FEED_URL").first" 1.1.0 6 "$ZIP_URL" 1 c2ln
    probe 0 "probe: a feed that lags once is retried"
    check "probe: the retry says what the feed offered" out_has "the feed offers 1.1.0 (build 6), not yet 1.2.0 (build 7)"
    feed_with "$work/old.xml" 1.1.0 6 "$ZIP_URL" 1 c2ln && serve "$FEED_URL" "$work/old.xml"
    probe 1 "probe: a feed that stays on the old version is refused"
    check "probe: that refusal names the attempts" out_has "does not offer 1.2.0 (build 7) after 2 attempts"
    rm -f "$(web_path "$FEED_URL")"
    probe 1 "probe: a missing feed is refused"
    check "probe: that refusal names the status" out_has "it offers HTTP 404"
    length=$(stat -f %z "$zip")
    feed_with "$work/bad.xml" 1.2.0 7 "$ZIP_URL" "$((length + 1))" "$signature" && serve "$FEED_URL" "$work/bad.xml"
    probe 1 "probe: a length that is not the download's is refused"
    check "probe: that refusal names both sizes" out_has "has $length bytes; the feed says $((length + 1))"
    publish_fixture "$zip"
    public=$KIT_PUBLIC probe 1 "probe: a signature that does not verify with the key is refused"
    check "probe: that refusal names the key" out_has "does not verify with the previous release's SUPublicEDKey"
    rm -f "$(web_path "$ZIP_URL")"
    probe 1 "probe: a missing enclosure is refused"
    check "probe: that refusal names the URL" out_has "the enclosure $ZIP_URL answers HTTP 404"
    mkdir -p "$work/appledouble" && cp "$zip" "$work/appledouble/Kite.zip"
    (cd "$work/appledouble" && touch ._Kite.app && zip -q Kite.zip ._Kite.app)
    publish_fixture "$work/appledouble/Kite.zip"
    probe 1 "probe: a download with an AppleDouble entry is refused"
    check "probe: that refusal is the zip check's" out_has "AppleDouble"
    publish_fixture "$zip"
    feed_with "$work/legacy.xml" 0.1.6 9 "$LEGACY_ZIP_URL" 1 c2ln && serve "$LEGACY_URL" "$work/legacy.xml"
    probe 1 "probe: a legacy feed on another version is refused" "${legacy_args[@]}"
    check "probe: that refusal names the versions" out_has "the legacy feed's latest item is 0.1.6, not 0.1.7"
    publish_fixture "$zip"
    rm -f "$(web_path "$LEGACY_ZIP_URL")"
    probe 1 "probe: a dead legacy enclosure is refused" "${legacy_args[@]}"
    check "probe: that refusal names the enclosure" out_has "0.1.7 enclosure $LEGACY_ZIP_URL answers HTTP 404"
    probe 2 "probe: --legacy-feed-url without --legacy-version is a usage error" --legacy-feed-url "$LEGACY_URL"
    run 2 "probe: missing options are a usage error" "$script_dir/feed-probe.sh" --feed-url "$FEED_URL"
}

guard_stubs() {
    local name
    for name in syspolicy_check spctl codesign hdiutil open osascript log curl xcrun; do
        [ -x "$work/stubs/$name" ] || continue
        [ "$(PATH="$work/stubs:$PATH" command -v "$name")" = "$work/stubs/$name" ] \
            || { echo "test-release-checks: the $name stub is not first on PATH; aborting" >&2; exit 1; }
    done
}

mkdir -p "$work/stubs"
make_sleeper
test_ed25519
test_gate_record
test_release_checks
test_smoke_launch
test_feed_probe

[ "$failures" -eq 0 ] && { echo "test-release-checks: all passed"; exit 0; }
echo "test-release-checks: $failures failed"
exit 1
