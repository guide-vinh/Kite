#!/bin/bash
# Self-test of scripts/dist.sh (`make test-dist-scripts`, part of `make test`; a few seconds, no build, no network,
# no keychain; scripts/test-dist-tool.sh tests the appcast and version helper itself):
#   - dist.sh on a fake repo in a temporary folder with stubs first on PATH for xcodebuild, codesign, security, spctl,
#     xcrun (notarytool, stapler), gh, git (logged, then the real git) and sign_update, all logging their calls:
#     argument checks; the dry run (no gh, no git at all, no notarytool, no sign_update; every file made; project.yml
#     unchanged); the zero-warning gate; the real run's guards (dirty tree, sign_update, an existing release); the
#     real run's publish order against a local bare repo as the releases remote (first run creates main with an empty
#     feed before `gh release create`, then pushes the item; a second run only pushes the item); the checkout's
#     origin check (accepted through a url.insteadOf rewrite and in ssh vs https form, another repo refused); verify-sign;
#     a republish of the latest version (`--republish`): refused without a release, with a build not greater than
#     the feed's and (dry run) without the local feed; the dry run only plans `gh release upload --clobber`; the real
#     run uploads to the existing release (never `release create`, no tag), then pushes the feed with the one item
#     replaced (new build, signature, length);
#   - scripts/project-setting.sh: the Release value of a setting (configs: Release: over base), also on project.yml.
# The releases repo and team in the test config are invented; the test aborts if any stub is not first on PATH.
# The temp folder (under $TMPDIR) is always removed. Exit status: 0 if every case passes, 1 otherwise.

# shellcheck disable=SC2329,SC2016  # predicates are invoked through check(); stub bodies are single-quoted on purpose
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
dist="$script_dir/dist.sh"
dist_tool=(python3 -I "$script_dir/dist-tool.py")
real_git=$(command -v git) || { echo "test-dist: git not found" >&2; exit 1; }
real_xcrun=$(command -v xcrun) || { echo "test-dist: xcrun not found" >&2; exit 1; }

work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-dist: mktemp failed" >&2; exit 1; }
trap 'rm -rf "$work"' EXIT
root="$work/root"
remote="$work/remote.git"
# Git never reads the developer's own configuration here (CLAUDE.md §8).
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
expect_status() { # <expected> <actual> <name>
    if [ "$2" -eq "$1" ]; then pass "$3"; else fail "$3" "exit $2, expected $1"; fi
}
out_has() { grep -q -- "$1" "$work/out"; }
out_lacks() { ! out_has "$1"; }
calls_have() { grep -qE -- "$1" "$work/calls" 2>/dev/null; }
calls_lack() { ! calls_have "$1"; }
file_has() { grep -qF -- "$2" "$1"; }
# Line number of the first call matching $1 (0 when absent).
call_line() { grep -nE -- "$1" "$work/calls" | head -n 1 | cut -d: -f1 | grep . || echo 0; }

tool() { # <expected status> <name> <dist-tool arguments...>
    local expected=$1 name=$2 status
    shift 2
    "${dist_tool[@]}" "$@" > "$work/out" 2>&1
    status=$?
    expect_status "$expected" "$status" "$name"
}

# py <code> <args...>: a Python check (python3 -I) that exits 0 when it holds.
py() { python3 -I -c "$1" "${@:2}"; }
readonly ITEMS='import sys, xml.etree.ElementTree as E
N = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
items = E.parse(sys.argv[1]).getroot().find("channel").findall("item")
print(" ".join(i.findtext(N + "shortVersionString") + "/" + i.findtext(N + "version") for i in items))'
items_are() { [ "$(py "$ITEMS" "$1")" = "$2" ]; }
project_yml() { # <file> <version> <build>
    cat > "$1" <<EOF
name: Kite
targets:
  Kite:
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.example.kite-test
        MARKETING_VERSION: "$2"
        CURRENT_PROJECT_VERSION: "$3"
        KITE_SPARKLE_PUBLIC_KEY: "${4-dGVzdC1wdWJsaWMta2V5}"
EOF
}

# release_layout_yml <file>: the layout of the real project.yml: Debug-safe empty Sparkle values in base, the real
# ones under configs: Release:, then a second target with its own bundle id.
release_layout_yml() {
    cat > "$1" <<'YML'
name: Kite
targets:
  Kite:
    info:
      properties:
        SUPublicEDKey: $(KITE_SPARKLE_PUBLIC_KEY)
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.example.kite-test
        MARKETING_VERSION: "0.1.0"
        CURRENT_PROJECT_VERSION: "2"
        # Empty in Debug: no updater there.
        KITE_SPARKLE_FEED_URL: ""
        KITE_SPARKLE_PUBLIC_KEY: ""
      configs:
        Debug:
          KITE_SPARKLE_PUBLIC_KEY: debug-key
        Release:
          KITE_SPARKLE_FEED_URL: https://example.invalid/appcast.xml # feed
          KITE_SPARKLE_PUBLIC_KEY: "cmVsZWFzZS1rZXk="
  KiteTests:
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.example.kite-test.tests
        KITE_SPARKLE_PUBLIC_KEY: tests-key
YML
}

setting_is() { # <file> <key> <expected>: the Release value of the Kite target
    [ "$("$script_dir/project-setting.sh" "$1" Kite "$2")" = "$3" ]
}

test_project_setting() {
    local yml="$work/layout.yml"
    release_layout_yml "$yml"
    check "the Release key wins over the empty base key" setting_is "$yml" KITE_SPARKLE_PUBLIC_KEY cmVsZWFzZS1rZXk=
    check "the Release feed URL is read without its comment" \
        setting_is "$yml" KITE_SPARKLE_FEED_URL https://example.invalid/appcast.xml
    check "a key without a Release entry falls back to base" setting_is "$yml" PRODUCT_BUNDLE_IDENTIFIER com.example.kite-test
    check "quotes are removed from base values" setting_is "$yml" MARKETING_VERSION 0.1.0
    check "an absent key prints nothing" setting_is "$yml" NO_SUCH_KEY ""
    check "the repo's project.yml has a non-empty Release public key" \
        test -n "$("$script_dir/project-setting.sh" "$script_dir/../project.yml" Kite KITE_SPARKLE_PUBLIC_KEY)"
}

# add <expected> <name> <version> <build> <out> [extra arguments...]: appcast-add with fixed test values.
add() {
    local expected=$1 name=$2 version=$3 build=$4 out=$5
    shift 5
    tool "$expected" "$name" appcast-add --out "$work/$out" --item-out "$work/$out.item" --title Kite \
        --link https://example.invalid/appcast.xml --version "$version" --build "$build" \
        --url "https://example.invalid/v$version/Kite.zip" --length 1234 --min-system 14.0 \
        --pub-date "Wed, 11 Nov 2026 00:00:00 GMT" "$@"
}

# Stubs: each logs "<name> <arguments>" to $work/calls.
stub() { # <name> <body>
    printf '#!/bin/bash\necho "%s $*" >> "%s/calls"\n%s\n' "$1" "$work" "$2" > "$work/stubs/$1"
    chmod +x "$work/stubs/$1"
}

write_stubs() {
    mkdir -p "$work/stubs" "$work/sparkle"
    stub git "exec '$real_git' \"\$@\""
    stub security "echo '  1) 1111111111111111111111111111111111111111 \"Developer ID Application: Example Studio (AAAAAAAAAA)\"'"
    stub spctl 'if [ "${STUB_SPCTL:-reject}" = accept ]; then echo accepted; exit 0; fi; echo rejected; exit 3'
    stub codesign 'case "$1" in
    -dvv) printf "Authority=Developer ID Application: Example Studio (AAAAAAAAAA)\nTeamIdentifier=AAAAAAAAAA\n" >&2
          echo "CodeDirectory v=20500 size=1 flags=0x10000(runtime) hashes=1+1 location=embedded" >&2 ;;
esac
exit 0'
    stub gh 'if [ "$1 $2" = "release view" ]; then
    [ -n "${STUB_GH_RELEASE_EXISTS:-}" ] && exit 0
    echo "release not found" >&2; exit 1
fi
exit 0'
    stub xcrun "case \"\$1 \$2\" in
    'notarytool submit') printf '<plist version=\"1.0\"><dict><key>id</key><string>test-id</string><key>status</key><string>Accepted</string></dict></plist>\n' ;;
    'stapler staple'|'stapler validate') echo ok ;;
    *) exec '$real_xcrun' \"\$@\" ;;
esac"
    write_xcodebuild_stub
    printf '#!/bin/bash\necho "sign_update $*" >> "%s/calls"\necho "sparkle:edSignature=\\"dGVzdC1zaWc=\\" length=\\"1\\""\n' \
        "$work" > "$work/sparkle/sign_update"
    chmod +x "$work/sparkle/sign_update"
}

# The xcodebuild stub writes an unsigned fake Kite.app (a copy of /bin/sleep) with the version and build number it is
# given, where a real Release build would put it; STUB_BUILD_WARNING adds a warning line to its output.
write_xcodebuild_stub() {
    stub xcodebuild 'while [ $# -gt 0 ]; do
    case "$1" in
        -derivedDataPath) derived=$2; shift ;;
        MARKETING_VERSION=*) version=${1#*=} ;;
        CURRENT_PROJECT_VERSION=*) build=${1#*=} ;;
    esac
    shift
done
app="$derived/Build/Products/Release/Kite.app"
rm -rf "$app" && mkdir -p "$app/Contents/MacOS" && cp /bin/sleep "$app/Contents/MacOS/Kite" || exit 1
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Kite</string>
<key>CFBundleIdentifier</key><string>com.example.kite-test</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$build</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
[ -n "${STUB_BUILD_WARNING:-}" ] && echo "Stub.swift:1:1: warning: stub warning"
echo "** BUILD SUCCEEDED **"'
}

# Aborts unless every stub is what PATH finds first, so no real gh, git push or notarytool can ever run here.
guard_stubs() {
    local name
    for name in git security spctl codesign gh xcrun xcodebuild; do
        [ "$(PATH="$work/stubs:$PATH" command -v "$name")" = "$work/stubs/$name" ] \
            || { echo "test-dist: the $name stub is not first on PATH; aborting" >&2; exit 1; }
    done
}

setup_repos() {
    mkdir -p "$root" && project_yml "$root/project.yml" 0.1.0 2 && printf 'build/\n' > "$root/.gitignore"
    "$real_git" -C "$root" init --quiet && "$real_git" -C "$root" add project.yml .gitignore \
        && "$real_git" -C "$root" commit --quiet -m "fake repo" && "$real_git" init --quiet --bare "$remote"
    cat > "$work/dist.conf" <<EOF
# test config: invented team and repo
KITE_TEAM_ID=AAAAAAAAAA
KITE_NOTARY_PROFILE=test-profile
KITE_RELEASES_REPO=example-owner/example-releases
KITE_RELEASES_BRANCH=main
KITE_SPARKLE_ACCOUNT=test-account
EOF
}

run_dist() { # <expected status> <name> <dist.sh arguments...>; output in $work/out
    local expected=$1 name=$2 status
    shift 2
    PATH="$work/stubs:$PATH" KITE_DIST_ROOT="$root" KITE_DIST_CONF="${TEST_CONF:-$work/dist.conf}" \
        SPARKLE_BIN="${TEST_SPARKLE_BIN:-$work/sparkle}" KITE_RELEASES_REMOTE="${TEST_RELEASES_REMOTE:-$remote}" \
        "$dist" "$@" > "$work/out" 2>&1
    status=$?
    expect_status "$expected" "$status" "$name"
}

test_dist_arguments() {
    rm -f "$work/calls"
    run_dist 2 "dist.sh without a command is refused"
    run_dist 2 "an unknown command is refused" publish
    run_dist 2 "dist without a version is refused" dist
    run_dist 2 "dist x.y is refused" dist 1.0 --dry-run
    run_dist 2 "dist with a leading zero is refused" dist 01.0.0 --dry-run
    run_dist 2 "dist with two versions is refused" dist 1.0.0 1.0.1 --dry-run
    run_dist 2 "dist with an unknown option is refused" dist 1.0.0 --force
    run_dist 2 "verify-sign with an argument is refused" verify-sign 1.0.0
        run_dist 1 "a lower version is refused" dist 0.0.9 --dry-run
    grep -v KITE_TEAM_ID "$work/dist.conf" > "$work/no-team.conf"
    TEST_CONF="$work/no-team.conf" run_dist 1 "an empty team id is refused" dist 1.0.0 --dry-run
    check "the refusal names KITE_TEAM_ID" out_has "KITE_TEAM_ID is empty"
    check "nothing was built after a refusal" calls_lack '^xcodebuild'
    STUB_BUILD_WARNING=1 run_dist 1 "a build warning fails the zero-warning gate" dist 1.0.0 --dry-run
    check "nothing is signed after the gate failed" calls_lack '^codesign'
}

test_dry_run() {
    local out="$root/build/dist/1.0.0"
    cp "$root/project.yml" "$work/project-before.yml"
    rm -f "$work/calls"
    run_dist 0 "the dry run exits 0" dist 1.0.0 --dry-run
    check "it builds 1.0.0 with the next build number" calls_have '^xcodebuild .*MARKETING_VERSION=1.0.0 CURRENT_PROJECT_VERSION=3'
    check "it signs without a timestamp" calls_have '^codesign --force --sign 1{40} --options runtime --timestamp=none'
    check "it runs no gh" calls_lack '^gh '
    check "it runs no git at all (no clone, fetch or push)" calls_lack '^git '
    check "it runs no notarytool or stapler" calls_lack '^xcrun (notarytool|stapler)'
    check "it runs no sign_update" calls_lack '^sign_update'
    check "project.yml is unchanged" cmp -s "$work/project-before.yml" "$root/project.yml"
    check "piped output has no escape codes" out_lacks $'\033'
    check "the dry run numbers its steps 1..5" out_has '^==> dist \[1/5\] Release build 1.0.0'
    check "the last dry-run step is 5/5" out_has '^==> dist \[5/5\] Publish v1.0.0'
    for file in Kite.app Kite-1.0.0.zip appcast.xml appcast-item.xml publish-plan.txt; do
        check "the dry run made $file" test -e "$out/$file"
        check "the file list names $file" out_has "build/dist/1.0.0/$file"
    done
    check "the zip holds Kite.app" sh -c "unzip -l '$out/Kite-1.0.0.zip' | grep -q ' Kite.app/Contents/Info.plist$'"
    check "the item is marked as not signed" file_has "$out/appcast-item.xml" 'NOT-SIGNED-DRY-RUN'
    check "the item takes the app's minimum system" file_has "$out/appcast-item.xml" '<sparkle:minimumSystemVersion>14.0<'
    check "the download URL is the release asset" file_has "$out/appcast-item.xml" \
        'url="https://github.com/example-owner/example-releases/releases/download/v1.0.0/Kite-1.0.0.zip"'
    check "the would-be feed has the one item" items_are "$out/appcast.xml" "1.0.0/3"
    check "the plan clones the releases repo" file_has "$out/publish-plan.txt" "git clone --quiet $remote"
    check "the plan creates main on the first run" file_has "$out/publish-plan.txt" "push --quiet -u origin main"
    check "the plan creates the release" file_has "$out/publish-plan.txt" "gh release create v1.0.0 $out/Kite-1.0.0.zip"
    check "the plan pushes the feed" file_has "$out/publish-plan.txt" "push --quiet origin main"
    check "the plan writes project.yml last" sh -c "tail -n 1 '$out/publish-plan.txt' | grep -q write-marketing-version"
    check "the plan is printed" out_has "gh release create v1.0.0"
}

test_dry_run_current_version() {
    rm -f "$work/calls"
    run_dist 0 "the dry run of the current version 0.1.0 exits 0" dist 0.1.0 --dry-run
    check "it builds 0.1.0 with the next build number" calls_have '^xcodebuild .*MARKETING_VERSION=0.1.0 CURRENT_PROJECT_VERSION=3'
    rm -rf "$root/build/dist/0.1.0"
}

test_dry_run_with_checkout() {
    local checkout="$root/build/dist/Kite-releases" out="$root/build/dist/1.0.0"
    mkdir -p "$checkout" && "$real_git" -C "$checkout" init --quiet
    add 0 "a local feed with 0.9.0 is prepared" 0.9.0 1 local.xml --signature b2xk
    cp "$work/local.xml" "$checkout/appcast.xml"
    run_dist 0 "a dry run starts from the local checkout's feed" dist 1.0.0 --dry-run
    check "the would-be feed keeps 0.9.0 and adds 1.0.0" items_are "$out/appcast.xml" "0.9.0/1 1.0.0/3"
    check "the plan fetches instead of cloning" file_has "$out/publish-plan.txt" "git -C $checkout fetch --quiet origin"
    check "the local feed is not changed" cmp -s "$work/local.xml" "$checkout/appcast.xml"
    add 0 "a local feed with 1.0.0 is prepared" 1.0.0 2 local-same.xml --signature b2xk
    cp "$work/local-same.xml" "$checkout/appcast.xml"
    run_dist 1 "a dry run of a version already in the feed is refused" dist 1.0.0 --dry-run
    rm -rf "$checkout"
}

test_real_run_guards() {
    rm -f "$work/calls"
    touch "$root/untracked.txt"
    run_dist 1 "a real run refuses a dirty tree" dist 1.0.0
    check "the refusal says the tree is not clean" out_has "working tree is not clean"
    rm -f "$root/untracked.txt"
    mkdir -p "$root/docs/design"
    echo design > "$root/docs/design/a.pen"
    STUB_GH_RELEASE_EXISTS=1 run_dist 1 "a dirty file under docs/design passes the tree check" dist 1.0.0
    check "it got past the tree check" out_lacks "working tree is not clean"
    check "it reached the release check" out_has "exists already"
    rm -rf "$root/docs"
    project_yml "$root/project.yml" 0.1.0 2 ""
    run_dist 1 "a real run refuses an empty Sparkle public key" dist 1.0.0
    check "the refusal names KITE_SPARKLE_PUBLIC_KEY" out_has "KITE_SPARKLE_PUBLIC_KEY is empty"
    release_layout_yml "$root/project.yml"
    run_dist 1 "a key set only under configs: Release: passes the key check" dist 1.0.0
    check "the Release key is read (no empty-key refusal)" out_lacks "KITE_SPARKLE_PUBLIC_KEY is empty"
    check "the Release-key run reached the next check (tree)" out_has "working tree is not clean"
    "$real_git" -C "$root" checkout --quiet -- project.yml
    TEST_SPARKLE_BIN="$work/nowhere" run_dist 1 "a real run refuses a missing sign_update" dist 1.0.0
    STUB_GH_RELEASE_EXISTS=1 run_dist 1 "a real run refuses an existing release" dist 1.0.0
    check "nothing was built by the refused runs" calls_lack '^xcodebuild'
    rm -rf "$root/build/dist/Kite-releases"
}

remote_feed() { "$real_git" --git-dir "$remote" show main:appcast.xml > "$work/remote-feed.xml" 2>/dev/null; }
remote_commits() { "$real_git" --git-dir "$remote" rev-list --count main; }

test_first_real_run() {
    rm -f "$work/calls"
    STUB_SPCTL=accept run_dist 0 "the first real run exits 0" dist 1.0.0
    check "it signs with the secure timestamp" calls_have '^codesign --force --sign 1{40} --options runtime --timestamp( |$)'
    check "it notarizes with the keychain profile" calls_have '^xcrun notarytool submit .* --keychain-profile test-profile'
    check "it signs the zip for Sparkle" calls_have '^sign_update --account test-account .*/build/dist/1.0.0/Kite-1.0.0.zip'
    local start create push
    start=$(call_line '^git .* push --quiet -u origin main')
    create=$(call_line '^gh release create v1.0.0 .* --repo example-owner/example-releases --target main')
    push=$(call_line '^git .* push --quiet origin main')
    check "main is created before the release" test "$start" -gt 0 -a "$start" -lt "$create"
    check "the feed item is pushed after the release" test "$create" -gt 0 -a "$create" -lt "$push"
    check "origin has main with the feed" remote_feed
    check "the pushed feed has the signed 1.0.0 item" items_are "$work/remote-feed.xml" "1.0.0/3"
    check "the pushed item carries sign_update's signature" file_has "$work/remote-feed.xml" 'edSignature="dGVzdC1zaWc="'
    check "main has the empty feed and the item commits" test "$(remote_commits)" -eq 2
    check "project.yml has the new version" file_has "$root/project.yml" 'MARKETING_VERSION: "1.0.0"'
    check "project.yml has the new build number" file_has "$root/project.yml" 'CURRENT_PROJECT_VERSION: "3"'
    check "the user is told to commit it" out_has "commit it"
    "$real_git" -C "$root" commit --quiet -am "release 1.0.0"
}

test_second_real_run() {
    run_dist 1 "the same version again is refused" dist 1.0.0
    rm -f "$work/calls"
    STUB_SPCTL=accept run_dist 0 "the second real run exits 0" dist 1.1.0
    check "main is not created again" calls_lack 'push --quiet -u origin'
    local create push
    create=$(call_line '^gh release create v1.1.0 ')
    push=$(call_line '^git .* push --quiet origin main')
    check "the release comes before the feed push" test "$create" -gt 0 -a "$create" -lt "$push"
    check "origin's feed is readable" remote_feed
    check "origin's feed has both items in order" items_are "$work/remote-feed.xml" "1.0.0/3 1.1.0/4"
    check "project.yml has 1.1.0" file_has "$root/project.yml" 'MARKETING_VERSION: "1.1.0"'
    "$real_git" -C "$root" commit --quiet -am "release 1.1.0"
}

# The existing checkout is accepted when url.insteadOf rewrites its origin (the configured URL or the same GitHub
# repo in another form matches) and refused when it is a clone of another repo. Each accepted run stops at the
# release check, after prepare_checkout fetched through the rewritten URL.
test_checkout_origin_identity() {
    local checkout="$root/build/dist/Kite-releases" github=https://github.com/example-owner/example-releases.git
    cp "$GIT_CONFIG_GLOBAL" "$work/gitconfig-before"
    "$real_git" config --global "url.file://$remote.insteadOf" "$remote"
    STUB_GH_RELEASE_EXISTS=1 run_dist 1 "a checkout whose origin insteadOf rewrites is accepted" dist 1.1.0
    check "it got past the clone check (configured URL)" out_has "exists already"
    cp "$work/gitconfig-before" "$GIT_CONFIG_GLOBAL"
    "$real_git" -C "$checkout" remote set-url origin "$github"
    "$real_git" config --global "url.$remote.insteadOf" "$github"
    TEST_RELEASES_REMOTE=git@github.com:Example-Owner/example-releases STUB_GH_RELEASE_EXISTS=1 \
        run_dist 1 "an https checkout of the ssh-form releases repo is accepted" dist 1.1.0
    check "it got past the clone check (ssh vs https)" out_has "exists already"
    TEST_RELEASES_REMOTE=git@github.com:example-owner/other-releases.git STUB_GH_RELEASE_EXISTS=1 \
        run_dist 1 "a checkout of another repo is refused" dist 1.1.0
    check "the refusal says it is not a clone" out_has "is not a clone of git@github.com:example-owner/other-releases.git"
    "$real_git" -C "$checkout" remote set-url origin "$remote"
    cp "$work/gitconfig-before" "$GIT_CONFIG_GLOBAL"
}

test_verify_sign() {
    cp "$root/project.yml" "$work/project-before.yml"
    rm -f "$work/calls"
    run_dist 0 "verify-sign exits 0" verify-sign
    check "it builds the current version and build number" calls_have '^xcodebuild .*MARKETING_VERSION=1.1.0 CURRENT_PROJECT_VERSION=4'
    check "it signs without a timestamp" calls_have '^codesign --force --sign 1{40} --options runtime --timestamp=none'
    check "it checks the Developer ID signature" out_has "check passed for $root/build/verify-sign/Kite.app"
    check "it publishes and notarizes nothing" calls_lack '^(gh |git |sign_update|xcrun (notarytool|stapler))'
    check "project.yml is unchanged by verify-sign" cmp -s "$work/project-before.yml" "$root/project.yml"
}

test_notarize() {
    local out="$root/build/notarize/1.1.0"
    cp "$root/project.yml" "$work/project-before.yml"
    run_dist 2 "notarize with an extra argument is refused" notarize 1.0.0
    run_dist 2 "notarize with an unknown option is refused" notarize --force
    rm -f "$work/calls"
    run_dist 0 "notarize --dry-run exits 0" notarize --dry-run
    check "it builds the current version with the next build number" \
        calls_have '^xcodebuild .*MARKETING_VERSION=1.1.0 CURRENT_PROJECT_VERSION=5'
    check "it made Kite.app" test -e "$out/Kite.app"
    check "it made the zip" test -e "$out/Kite-1.1.0.zip"
    check "it prints the notarize command" out_has "notarize $out/Kite.app $out/Kite-1.1.0.zip --keychain-profile test-profile"
    check "it prints the staple command" out_has "xcrun stapler staple $out/Kite.app"
    check "it runs no notarytool or stapler" calls_lack '^xcrun (notarytool|stapler)'
    check "it runs no gh, git or sign_update" calls_lack '^(gh |git |sign_update)'
    check "project.yml is unchanged by the dry run" cmp -s "$work/project-before.yml" "$root/project.yml"
    rm -f "$work/calls"
    STUB_SPCTL=accept run_dist 0 "notarize exits 0" notarize
    check "it signs with the secure timestamp" calls_have '^codesign --force --sign 1{40} --options runtime --timestamp( |$)'
    check "it submits to notarytool with the keychain profile" \
        calls_have '^xcrun notarytool submit .* --keychain-profile test-profile'
    check "it staples" calls_have '^xcrun stapler staple '
    check "it validates the staple" calls_have '^xcrun stapler validate '
    check "it made the final zip" test -e "$out/Kite-1.1.0.zip"
    check "it runs no gh, git or sign_update (real run)" calls_lack '^(gh |git |sign_update)'
    check "project.yml is unchanged by the real run" cmp -s "$work/project-before.yml" "$root/project.yml"
}

zip_length_matches() { # <feed> <zip>: the enclosure length of the 1.1.0 item is the zip's size
    py 'import os, sys, xml.etree.ElementTree as E
N = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
for item in E.parse(sys.argv[1]).getroot().find("channel").findall("item"):
    if item.findtext(N + "shortVersionString") == "1.1.0":
        sys.exit(0 if item.find("enclosure").get("length") == str(os.path.getsize(sys.argv[2])) else 1)
sys.exit(1)' "$1" "$2"
}

# Republish of 1.1.0 (released as build 4 by test_second_real_run; project.yml has 1.1.0 build 4).
test_republish_guards() {
    local checkout="$root/build/dist/Kite-releases"
    rm -f "$work/calls"
    run_dist 1 "republish of a version without a release is refused" dist 1.1.0 --republish
    check "the refusal says there is no release to republish" out_has "no release v1.1.0 in example-owner/example-releases to republish"
    project_yml "$root/project.yml" 1.1.0 3
    "$real_git" -C "$root" commit --quiet -am "build number behind the feed"
    STUB_GH_RELEASE_EXISTS=1 run_dist 1 "republish with a build not greater than the feed's is refused" dist 1.1.0 --republish
    check "the refusal names the feed's build" out_has "build 4 is not greater than build 4 in the feed"
    "$real_git" -C "$root" reset --quiet --hard HEAD~1
    mv "$checkout" "$work/checkout-aside"
    run_dist 1 "a republish dry run without the local feed is refused" dist 1.1.0 --republish --dry-run
    mv "$work/checkout-aside" "$checkout"
    check "nothing was built or uploaded by the refused republishes" calls_lack '^(xcodebuild|gh release (upload|create))'
}

test_republish_dry_run() {
    local out="$root/build/dist/1.1.0" checkout="$root/build/dist/Kite-releases"
    cp "$root/project.yml" "$work/project-before.yml"
    cp "$checkout/appcast.xml" "$work/feed-before.xml"
    rm -f "$work/calls"
    run_dist 0 "the republish dry run exits 0" dist 1.1.0 --republish --dry-run
    check "it builds 1.1.0 with build 5" calls_have '^xcodebuild .*MARKETING_VERSION=1.1.0 CURRENT_PROJECT_VERSION=5'
    check "it says what it replaces" out_has "replaces the zip of release v1.1.0 and its feed item (build 4) with build 5"
    check "the republish dry run runs no gh or git" calls_lack '^(gh |git )'
    check "the would-be feed replaces the 1.1.0 item" items_are "$out/appcast.xml" "1.0.0/3 1.1.0/5"
    check "the plan uploads to the existing release with --clobber" file_has "$out/publish-plan.txt" \
        "gh release upload v1.1.0 $out/Kite-1.1.0.zip --repo example-owner/example-releases --clobber"
    check "the plan creates no release" sh -c "! grep -q 'release create' '$out/publish-plan.txt'"
    check "the plan pushes the feed" file_has "$out/publish-plan.txt" "push --quiet origin main"
    check "the republish dry run leaves project.yml" cmp -s "$work/project-before.yml" "$root/project.yml"
    check "the republish dry run leaves the local feed" cmp -s "$work/feed-before.xml" "$checkout/appcast.xml"
}

test_republish_real_run() {
    local commits upload push
    commits=$(remote_commits)
    rm -f "$work/calls"
    STUB_GH_RELEASE_EXISTS=1 STUB_SPCTL=accept run_dist 0 "the republish real run exits 0" dist 1.1.0 --republish
    check "gh uploads the zip to the existing release with --clobber" \
        calls_have '^gh release upload v1\.1\.0 .*/build/dist/1\.1\.0/Kite-1\.1\.0\.zip --repo example-owner/example-releases --clobber$'
    check "gh never creates a release" calls_lack '^gh release create'
    check "no tag is made or moved" calls_lack '^git .*( tag |push .*(--tags|--force|refs/tags))'
    upload=$(call_line '^gh release upload ')
    push=$(call_line '^git .* push --quiet origin main')
    check "the zip is uploaded before the feed is pushed" test "$upload" -gt 0 -a "$upload" -lt "$push"
    check "origin's feed is readable after the republish" remote_feed
    check "origin's feed has exactly one 1.1.0 item, now build 5" items_are "$work/remote-feed.xml" "1.0.0/3 1.1.0/5"
    check "the new item carries sign_update's signature" file_has "$work/remote-feed.xml" 'edSignature="dGVzdC1zaWc="'
    check "the new item's length is the new zip's size" \
        zip_length_matches "$work/remote-feed.xml" "$root/build/dist/1.1.0/Kite-1.1.0.zip"
    check "the feed commit is one more commit on main" test "$(remote_commits)" -eq "$((commits + 1))"
    check "the release notes name the new build" calls_have '^gh release edit v1\.1\.0 .*--notes Kite 1\.1\.0 \(build 5\)'
    check "project.yml keeps 1.1.0" file_has "$root/project.yml" 'MARKETING_VERSION: "1.1.0"'
    check "project.yml has build 5" file_has "$root/project.yml" 'CURRENT_PROJECT_VERSION: "5"'
    check "the user is told it was republished" out_has "republished v1.1.0 as build 5"
}

write_stubs
guard_stubs
setup_repos || { echo "test-dist: cannot set up the fake repos" >&2; exit 1; }
test_project_setting
test_dist_arguments
test_dry_run
test_dry_run_current_version
test_dry_run_with_checkout
test_real_run_guards
test_first_real_run
test_second_real_run
test_checkout_origin_identity
test_verify_sign
test_notarize
test_republish_guards
test_republish_dry_run
test_republish_real_run

if [ "$failures" -eq 0 ]; then
    echo "test-dist: all cases passed"
    exit 0
fi
echo "test-dist: $failures case(s) failed"
exit 1
