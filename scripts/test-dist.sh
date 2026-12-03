#!/bin/bash
# Self-test of scripts/dist.sh (`make test-dist-scripts`, part of `make test`; a few seconds, no build, no network,
# no keychain; scripts/test-dist-tool.sh tests the appcast and version helper itself):
#   - dist.sh on a fake repo in a temporary folder with stubs first on PATH for xcodebuild, codesign, security, spctl,
#     xcrun (notarytool, stapler), gh (a fake GitHub: releases and their assets in a folder), git (logged, then the
#     real git) and sign_update, all logging their calls: argument checks; the built Info.plist's SUFeedURL must be
#     the releases repo's latest-release feed (and the repo's own project.yml and dist.conf agree); the dry run (no
#     gh, no git at all, no notarytool, no sign_update; every file made; one `gh release create` with the zip and
#     appcast.xml in the Kite repo, --verify-tag after the planned project.yml commit, tag and tag push; project.yml
#     unchanged); the bridge dry run (legacy repo set: also the old
#     way to the legacy repo, its own feed with legacy zip URLs, after the Kite repo release; the new feed starts from
#     the legacy checkout's history; unset: the checkout is ignored); the zero-warning gate; the real run's guards
#     (dirty tree, sign_update, an existing release in either repo, another branch, a remote that is not the releases
#     repo, an existing local tag); the bridge real run (project.yml committed and tagged v1.0.0, only the tag pushed
#     to the fake source repo, before the release; zip and feed assets in the Kite repo, marked latest; legacy main created with an empty feed before its `gh release create`, then its item
#     pushed); the next real run without the legacy repo (feed downloaded from the latest release, both items, nothing
#     sent to the legacy repo); a latest release without appcast.xml is refused; the legacy checkout's origin check
#     (accepted through a url.insteadOf rewrite and in ssh vs https form, another repo refused); verify-sign; a
#     republish of the latest version (`--republish`): refused without a release, with a build not greater than the
#     feed's, (dry run) without the local feed, and (bridge) when the legacy feed lacks the version; the dry run only
#     plans `gh release upload --clobber` of the zip and feed; the real run replaces both assets of the existing
#     release (never `release create`, no git) with the one item replaced (new build, signature, length);
#   - the release zip (Kite-<x.y.z>-macOS.zip, not GitHub's "Source code" name): ditto without resource forks,
#     xattrs or quarantine, then checked (zipinfo, plain unzip, codesign; real runs also staple and spctl); a zip with
#     an AppleDouble entry (ditto stub STUB_DITTO_APPLEDOUBLE) stops the run before anything is published; the disk
#     image Kite-<x.y.z>.dmg (hdiutil stub: records the image folder) is signed, notarized in real runs and published
#     with the zip (not to the legacy repo);
#   - SECFIX 2: a real run signs each feed with sign_update (the stub signs for real with an RFC 8032 test key) and
#     checks the signature against project.yml's KITE_SPARKLE_PUBLIC_KEY; a feed signed with another key stops the run
#     before anything is published; a feed built on a signed one carries exactly one, new signature;
#   - RELCHECK: the release checks and the smoke launch (stubs KITE_DIST_RELEASE_CHECKS, KITE_DIST_SMOKE_LAUNCH; the
#     scripts themselves are tested by scripts/test-release-checks.sh) run after the appcast item and before any
#     commit, tag or gh release; --notarized only in real runs; a failure of either stops the run with nothing
#     published; a real run with a latest release downloads its zip into build/dist/previous/ and passes that app as
#     --previous-app; a configured legacy repo that is archived is refused before its checkout;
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
app_remote="$work/app.git" # the releases repo's git side (the source repo): receives the release tags
gh_store="$work/github"
# Git never reads the developer's own configuration here (CLAUDE.md §8).
export GIT_CONFIG_GLOBAL="$work/gitconfig" GIT_CONFIG_NOSYSTEM=1
printf '[user]\n\tname = Test\n\temail = test@example.invalid\n[init]\n\tdefaultBranch = main\n' > "$GIT_CONFIG_GLOBAL"
# The fake root's origin is the releases repo's GitHub URL, rewritten to the local bare repo (as url.insteadOf would).
printf '[url "%s"]\n\tinsteadOf = https://github.com/example-owner/example-app.git\n' "$app_remote" >> "$GIT_CONFIG_GLOBAL"

# The feed signing key of the sign_update stub: RFC 8032 test vector 1 (secret, and its public key in base64, as
# project.yml holds SUPublicEDKey). The stub signs a feed for real, so dist.sh's check against the key is exercised.
readonly TEST_FEED_SECRET=9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60
readonly TEST_FEED_PUBLIC_KEY=11qYAYKxCrfVS/7TyWQHOg7hcvPapiMlrwIaaPcHURo=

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
# The only git call is the tree check (scripts/dirty-paths.sh: git status); nothing is cloned, committed or pushed.
only_status_git() { ! grep -E '^git ' "$work/calls" | grep -qv ' status --porcelain '; }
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
        KITE_SPARKLE_PUBLIC_KEY: "${4-$TEST_FEED_PUBLIC_KEY}"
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
    stub ditto "'$(command -v ditto)' \"\$@\" || exit 1
[ -n \"\${STUB_DITTO_APPLEDOUBLE:-}\" ] && [ \"\$1 \$2\" = '-c -k' ] || exit 0
extra=\$(mktemp -d '$work/appledouble.XXXXXX') && touch \"\$extra/._Kite.app\" && cd \"\$extra\" && zip -q \"\${@: -1}\" ._Kite.app"
    write_hdiutil_stub
    stub security "echo '  1) 1111111111111111111111111111111111111111 \"Developer ID Application: Example Studio (AAAAAAAAAA)\"'"
    stub spctl 'if [ "${STUB_SPCTL:-reject}" = accept ]; then echo accepted; exit 0; fi; echo rejected; exit 3'
    stub codesign 'case "$1" in
    -dvv) printf "Authority=Developer ID Application: Example Studio (AAAAAAAAAA)\nTeamIdentifier=AAAAAAAAAA\n" >&2
          echo "CodeDirectory v=20500 size=1 flags=0x10000(runtime) hashes=1+1 location=embedded" >&2 ;;
esac
exit 0'
    write_gh_stub
    stub xcrun "case \"\$1 \$2\" in
    'notarytool submit') printf '<plist version=\"1.0\"><dict><key>id</key><string>test-id</string><key>status</key><string>Accepted</string></dict></plist>\n' ;;
    'stapler staple'|'stapler validate') echo ok ;;
    *) exec '$real_xcrun' \"\$@\" ;;
esac"
    write_xcodebuild_stub
    stub release-checks '[ -z "${STUB_CHECKS_FAIL:-}" ] || { echo "release-checks: stub failure" >&2; exit 1; }'
    stub smoke-launch '[ -z "${STUB_SMOKE_FAIL:-}" ] || { echo "smoke-launch: stub failure" >&2; exit 1; }'
    write_feed_signer
    # sign_update: a zip gets a fixed signature line; a feed (.xml) gets a real signature block appended (with
    # STUB_FEED_SIGNATURE=wrong: one made with another key).
    printf '#!/bin/bash\necho "sign_update $*" >> "%s/calls"\ncase "${*: -1}" in\n    *.xml) exec python3 -I -B "%s" "%s" "${*: -1}" ;;\nesac\necho "sparkle:edSignature=\\"dGVzdC1zaWc=\\" length=\\"1\\""\n' \
        "$work" "$work/sparkle/sign-feed.py" "$script_dir/ed25519-verify.py" > "$work/sparkle/sign_update"
    chmod +x "$work/sparkle/sign_update"
}

# sign-feed.py <ed25519-verify.py> <feed>: appends sign_update's signature block (RFC 8032 5.1.6 on the verifier's
# own curve arithmetic) over the whole file, with TEST_FEED_SECRET (another secret when STUB_FEED_SIGNATURE=wrong).
write_feed_signer() {
    cat > "$work/sparkle/sign-feed.py" <<EOF
import base64, hashlib, importlib.util, os, sys
spec = importlib.util.spec_from_file_location("verifier", sys.argv[1])
v = importlib.util.module_from_spec(spec)
spec.loader.exec_module(v)
secret = "$TEST_FEED_SECRET" if os.environ.get("STUB_FEED_SIGNATURE") != "wrong" else "11" * 32
def compress(point):
    z = v.inverse(point[2])
    x, y = point[0] * z % v.FIELD, point[1] * z % v.FIELD
    return (y | ((x & 1) << 255)).to_bytes(32, "little")
digest = hashlib.sha512(bytes.fromhex(secret)).digest()
a = int.from_bytes(digest[:32], "little") & ((1 << 254) - 8) | (1 << 254)
public = compress(v.point_multiply(a, v.BASE))
message = open(sys.argv[2], "rb").read()
r = int.from_bytes(hashlib.sha512(digest[32:] + message).digest(), "little") % v.ORDER
encoded_r = compress(v.point_multiply(r, v.BASE))
k = int.from_bytes(hashlib.sha512(encoded_r + public + message).digest(), "little") % v.ORDER
signature = base64.b64encode(encoded_r + ((r + k * a) % v.ORDER).to_bytes(32, "little")).decode()
with open(sys.argv[2], "ab") as feed:
    feed.write(f"<!-- sparkle-signatures:\\nedSignature: {signature}\\nlength: {len(message)}\\n-->\\n".encode())
EOF
}

# The gh stub is a fake GitHub in $gh_store/<owner_repo>/<tag>/ (the assets) with <owner_repo>/latest naming the
# latest release: view (a tag, or the latest; "release not found"), create (assets, becomes latest), upload,
# download (one --pattern), edit. Messages follow the real gh where dist.sh reads them.
write_gh_stub() {
    stub gh "store='$gh_store' app_remote='$app_remote' real_git='$real_git'"'
if [ "$1 $2" = "repo view" ]; then
    if [ -e "$store/${3//\//_}/archived" ]; then echo true; else echo false; fi
    exit 0
fi
[ "$1" = release ] || exit 0
command=$2; shift 2
tag="" repo="" pattern="" dir="" files=() verify=0
while [ $# -gt 0 ]; do
    case "$1" in
        --repo) repo=$2; shift ;;
        --verify-tag) verify=1 ;;
        --pattern) pattern=$2; shift ;;
        --dir) dir=$2; shift ;;
        --title|--notes|--target|--json|--jq) shift ;;
        --*) ;;
        *) if [ -z "$tag" ]; then tag=$1; else files+=("$1"); fi ;;
    esac
    shift
done
base="$store/${repo//\//_}"
case "$command" in
    view)
        [ -n "$tag" ] || tag=$(cat "$base/latest" 2> /dev/null)
        [ -n "$tag" ] && [ -d "$base/$tag" ] || { echo "release not found" >&2; exit 1; }
        echo "$tag" ;;
    create)
        [ ! -d "$base/$tag" ] || { echo "a release with the same tag name already exists: $tag" >&2; exit 1; }
        [ "$verify" -eq 0 ] || [ "$repo" != example-owner/example-app ] \
            || "$real_git" --git-dir "$app_remote" rev-parse --verify --quiet "refs/tags/$tag" > /dev/null \
            || { echo "tag $tag doesn'"'"'t exist in the remote repository" >&2; exit 1; }
        mkdir -p "$base/$tag" && cp "${files[@]}" "$base/$tag/" && echo "$tag" > "$base/latest" ;;
    upload) [ -d "$base/$tag" ] && cp "${files[@]}" "$base/$tag/" ;;
    download)
        matches=()
        for file in "$base/$tag"/*; do
            # shellcheck disable=SC2254  # the pattern is a glob on purpose, as gh matches it
            case "${file##*/}" in $pattern) matches+=("$file") ;; esac
        done
        [ ${#matches[@]} -gt 0 ] || { echo "no assets match the file pattern" >&2; exit 1; }
        mkdir -p "$dir" && cp "${matches[@]}" "$dir/" ;;
    edit) [ -d "$base/$tag" ] ;;
esac'
}

# The hdiutil stub: create writes the image folder's layout into the "image"; attach makes the mount point hold an
# app (the image's), detach moves it away so the mount point can be removed.
write_hdiutil_stub() {
    stub hdiutil "work='$work'"'
case "$1" in
    create)
        while [ $# -gt 1 ]; do [ "$1" = -srcfolder ] && src=$2; shift; done
        { cd "$src" && find . | sort && echo "Applications -> $(readlink Applications)"; } > "$1" ;;
    attach)
        while [ $# -gt 1 ]; do [ "$1" = -mountpoint ] && mount=$2; shift; done
        mkdir -p "$mount/Kite.app/Contents/MacOS" ;;
    detach) mv "${@: -1}/Kite.app" "$(mktemp -d "$work/detached.XXXXXX")/" ;;
    *) exit 64 ;;
esac'
}

# The xcodebuild stub writes an unsigned fake Kite.app (a copy of /bin/sleep) with the version and build number it is
# given and the feed URL of the test config (STUB_FEED_URL overrides it), where a real Release build would put it;
# STUB_BUILD_WARNING adds a warning line to its output.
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
<key>SUFeedURL</key><string>${STUB_FEED_URL:-https://github.com/example-owner/example-app/releases/latest/download/appcast.xml}</string>
</dict></plist>
PLIST
[ -n "${STUB_BUILD_WARNING:-}" ] && echo "Stub.swift:1:1: warning: stub warning"
echo "** BUILD SUCCEEDED **"'
}

# Aborts unless every stub is what PATH finds first, so no real gh, git push or notarytool can ever run here.
guard_stubs() {
    local name
    for name in git security spctl codesign gh xcrun xcodebuild ditto hdiutil; do
        [ "$(PATH="$work/stubs:$PATH" command -v "$name")" = "$work/stubs/$name" ] \
            || { echo "test-dist: the $name stub is not first on PATH; aborting" >&2; exit 1; }
    done
}

setup_repos() {
    mkdir -p "$root" && project_yml "$root/project.yml" 0.1.0 2 && printf 'build/\n' > "$root/.gitignore"
    "$real_git" -C "$root" init --quiet && "$real_git" -C "$root" add project.yml .gitignore \
        && "$real_git" -C "$root" commit --quiet -m "fake repo" && "$real_git" init --quiet --bare "$remote" \
        && "$real_git" init --quiet --bare "$app_remote" \
        && "$real_git" -C "$root" remote add origin https://github.com/example-owner/example-app.git
    cat > "$work/dist.conf" <<EOF
# test config: invented team and repos
KITE_TEAM_ID=AAAAAAAAAA
KITE_NOTARY_PROFILE=test-profile
KITE_RELEASES_REPO=example-owner/example-app
KITE_RELEASES_BRANCH=main
KITE_SPARKLE_ACCOUNT=test-account
EOF
    { cat "$work/dist.conf"
      printf 'KITE_LEGACY_RELEASES_REPO=example-owner/example-releases\nKITE_LEGACY_RELEASES_BRANCH=main\n'; } \
        > "$work/bridge.conf"
}

run_dist() { # <expected status> <name> <dist.sh arguments...>; output in $work/out
    local expected=$1 name=$2 status
    shift 2
    PATH="$work/stubs:$PATH" KITE_DIST_ROOT="$root" KITE_DIST_CONF="${TEST_CONF:-$work/dist.conf}" \
        KITE_DIST_LOCAL_CONF="${TEST_LOCAL_CONF:-$work/no-local.conf}" KITE_TEAM_ID="${TEST_TEAM_ID:-}" \
        SPARKLE_BIN="${TEST_SPARKLE_BIN:-$work/sparkle}" KITE_LEGACY_RELEASES_REMOTE="${TEST_LEGACY_REMOTE:-$remote}" \
        KITE_DIST_RELEASE_CHECKS="$work/stubs/release-checks" KITE_DIST_SMOKE_LAUNCH="$work/stubs/smoke-launch" \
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
    check "the refusal says there is no team id" out_has "no Developer ID team id"
    sed 's/^KITE_LEGACY_RELEASES_REPO=.*/KITE_LEGACY_RELEASES_REPO=example-owner\/example-app/' "$work/bridge.conf" \
        > "$work/same-legacy.conf"
    TEST_CONF="$work/same-legacy.conf" run_dist 1 "a legacy repo equal to the releases repo is refused" dist 1.0.0 --dry-run
    check "that refusal names KITE_LEGACY_RELEASES_REPO" out_has "KITE_LEGACY_RELEASES_REPO in"
    grep -v KITE_LEGACY_RELEASES_BRANCH "$work/bridge.conf" > "$work/no-legacy-branch.conf"
    TEST_CONF="$work/no-legacy-branch.conf" run_dist 1 "a legacy repo without its branch is refused" dist 1.0.0 --dry-run
    check "nothing was built after a refusal" calls_lack '^xcodebuild'
    STUB_BUILD_WARNING=1 run_dist 1 "a build warning fails the zero-warning gate" dist 1.0.0 --dry-run
    check "nothing is signed after the gate failed" calls_lack '^codesign'
}

readonly MAIN_REPO=example-owner/example-app LEGACY_REPO=example-owner/example-releases
readonly MAIN_FEED_URL=https://github.com/example-owner/example-app/releases/latest/download/appcast.xml
main_zip_url() { echo "https://github.com/$MAIN_REPO/releases/download/v$1/Kite-$1-macOS.zip"; }
legacy_zip_url() { echo "https://github.com/$LEGACY_REPO/releases/download/v$1/Kite-$1-macOS.zip"; }
# The fake GitHub of the gh stub: one folder per release, its assets inside; "latest" names the latest tag.
release_dir() { echo "$gh_store/${1//\//_}/$2"; }
latest_tag() { cat "$gh_store/${1//\//_}/latest" 2> /dev/null; }
plan_has() { file_has "$1/publish-plan.txt" "$2"; }
plan_lacks() { ! plan_has "$@"; }
plan_line() { grep -nF -- "$2" "$1/publish-plan.txt" | head -n 1 | cut -d: -f1 | grep . || echo 0; }

# The team id: dist.conf's placeholder is refused; the local file is used; the environment wins over both.
test_team_id() {
    sed 's/^KITE_TEAM_ID=.*/KITE_TEAM_ID=YOURTEAMID/' "$work/dist.conf" > "$work/placeholder.conf"
    printf '# local\nKITE_TEAM_ID=BBBBBBBBBB\n' > "$work/local.conf"
    rm -f "$work/calls"
    TEST_CONF="$work/placeholder.conf" run_dist 1 "the placeholder team id is refused" dist 1.0.0 --dry-run
    check "the refusal names the environment variable" out_has "export KITE_TEAM_ID=<id>"
    check "the refusal names the local file" out_has "KITE_TEAM_ID=<id> in $work/no-local.conf"
    check "nothing is built with the placeholder" calls_lack '^xcodebuild'
    TEST_CONF="$work/placeholder.conf" TEST_LOCAL_CONF="$work/local.conf" \
        run_dist 1 "the local file's team id is used" dist 1.0.0 --dry-run
    check "the local team id reaches the signing identity lookup" out_has "BBBBBBBBBB"
    TEST_CONF="$work/placeholder.conf" TEST_LOCAL_CONF="$work/local.conf" TEST_TEAM_ID=AAAAAAAAAA \
        run_dist 0 "the environment's team id wins over the local file" dist 1.0.0 --dry-run
    check "the environment's team id signs" out_lacks "BBBBBBBBBB"
    rm -rf "$root/build/dist/1.0.0"
}

test_feed_url() {
    local expected
    rm -f "$work/calls"
    STUB_FEED_URL=https://raw.githubusercontent.com/example-owner/example-releases/main/appcast.xml \
        run_dist 1 "a build whose SUFeedURL is not the releases repo's feed is refused" dist 1.0.0 --dry-run
    check "the refusal names the expected feed URL" out_has "not $MAIN_FEED_URL"
    check "nothing is signed after the feed URL check failed" calls_lack '^codesign'
    expected="https://github.com/$(sed -n 's/^KITE_RELEASES_REPO=//p' "$script_dir/dist.conf")/releases/latest/download/appcast.xml"
    check "the repo's project.yml Release feed URL is the feed dist.sh publishes (repo's dist.conf)" \
        setting_is "$script_dir/../project.yml" KITE_SPARKLE_FEED_URL "$expected"
    check "the repo's feed is the Kite repo's latest release asset" \
        test "$expected" = https://github.com/guide-vinh/Kite/releases/latest/download/appcast.xml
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
    check "the dry run numbers its steps 1..8" out_has '^==> dist \[1/8\] Release build 1.0.0'
    check "the dry run makes the disk image in step 4/8" out_has '^==> dist \[4/8\] Disk image Kite-1.0.0.dmg (dry run: not notarized)'
    check "the dry run runs the release checks in step 6/8" out_has '^==> dist \[6/8\] Release checks'
    check "the dry run commits and tags in step 7/8" out_has '^==> dist \[7/8\] Commit project.yml and tag v1.0.0'
    check "the last dry-run step is 8/8" out_has '^==> dist \[8/8\] Publish v1.0.0 to example-owner/example-app'
    check "the dry run checks the package (not notarized)" \
        calls_have "^release-checks package $out/Kite-1.0.0-macOS.zip $out/Kite-1.0.0.dmg --item $out/appcast-item.xml --version 1.0.0 --build 3\$"
    check "the dry run smoke-launches the final zip" calls_have "^smoke-launch $out/Kite-1.0.0-macOS.zip\$"
    check "the dry run checks after the appcast item is written" test -e "$out/appcast-item.xml"
    check "ditto zips without resource forks, xattrs or quarantine" \
        calls_have '^ditto -c -k --norsrc --noextattr --noqtn --keepParent .*/Kite.app .*/Kite-1.0.0-macOS.zip$'
    check "the zip check passed" out_has "zip check passed for $out/Kite-1.0.0-macOS.zip"
    check "the zip holds no AppleDouble entry" sh -c "! zipinfo -1 '$out/Kite-1.0.0-macOS.zip' | grep -qE '\._|__MACOSX'"
    check "the image is named with the version" calls_have '^hdiutil create -volname Kite 1.0.0 .* -format UDZO '
    check "the image holds the app" grep -qx './Kite.app/Contents/MacOS/Kite' "$out/Kite-1.0.0.dmg"
    check "the image holds the Applications link" grep -qx 'Applications -> /Applications' "$out/Kite-1.0.0.dmg"
    check "the image is signed without a timestamp" calls_have '^codesign --force --sign 1{40} --timestamp=none .*/Kite-1.0.0.dmg$'
    for file in Kite.app Kite-1.0.0-macOS.zip Kite-1.0.0.dmg appcast.xml appcast-item.xml publish-plan.txt; do
        check "the dry run made $file" test -e "$out/$file"
        check "the file list names $file" out_has "build/dist/1.0.0/$file"
    done
    check "no legacy feed without the legacy repo" test ! -e "$out/legacy-appcast.xml"
    check "the zip holds Kite.app" sh -c "unzip -l '$out/Kite-1.0.0-macOS.zip' | grep -q ' Kite.app/Contents/Info.plist$'"
    check "the item is marked as not signed" file_has "$out/appcast-item.xml" 'NOT-SIGNED-DRY-RUN'
    check "the item takes the app's minimum system" file_has "$out/appcast-item.xml" '<sparkle:minimumSystemVersion>14.0<'
    check "the download URL is the release asset of the Kite repo" \
        file_has "$out/appcast-item.xml" "url=\"$(main_zip_url 1.0.0)\""
    check "the feed's link is the latest-release asset URL" file_has "$out/appcast.xml" "<link>$MAIN_FEED_URL</link>"
    check "the would-be feed has the one item" items_are "$out/appcast.xml" "1.0.0/3"
    check "the plan creates the release with the zip and the feed as assets" \
        plan_has "$out" "gh release create v1.0.0 $out/Kite-1.0.0-macOS.zip $out/Kite-1.0.0.dmg $out/appcast.xml --repo $MAIN_REPO --verify-tag"
    check "the plan marks the release as the latest" plan_has "$out" "--latest"
    check "the plan commits only project.yml" plan_has "$out" "git -C $root commit --quiet -m chore\(release\):\ Kite\ 1.0.0\ \(build\ 3\) -- project.yml"
    check "the plan tags the release commit" plan_has "$out" "git -C $root tag -a v1.0.0"
    check "the plan pushes only the tag" plan_has "$out" "git -C $root push --quiet origin refs/tags/v1.0.0"
    check "the plan pushes no branch" sh -c "! grep -E '^  git .* push .*(main|HEAD)' '$out/publish-plan.txt'"
    check "the plan never names the legacy repo" plan_lacks "$out" "$LEGACY_REPO"
    check "the plan writes project.yml before its commit" \
        test "$(plan_line "$out" write-marketing-version)" -gt 0 -a "$(plan_line "$out" write-marketing-version)" -lt "$(plan_line "$out" " commit ")"
    check "the plan commits before it tags" test "$(plan_line "$out" " commit ")" -lt "$(plan_line "$out" " tag -a ")"
    check "the plan pushes the tag before the release is created" \
        test "$(plan_line "$out" "refs/tags/v1.0.0")" -lt "$(plan_line "$out" "gh release create")"
    check "the plan is printed" out_has "gh release create v1.0.0"
}

# The bridge release (legacy repo set): the same release is also published the old way to the legacy repo.
test_dry_run_bridge() {
    local out="$root/build/dist/1.0.0" main legacy
    rm -f "$work/calls"
    TEST_CONF="$work/bridge.conf" run_dist 0 "the bridge dry run exits 0" dist 1.0.0 --dry-run
    check "the bridge dry run runs no gh or git" calls_lack '^(gh |git )'
    check "the bridge dry run has nine steps" out_has '^==> dist \[9/9\] Publish v1.0.0 to the legacy repo example-owner/example-releases'
    check "the main feed points at the Kite repo's zip" file_has "$out/appcast-item.xml" "url=\"$(main_zip_url 1.0.0)\""
    check "the legacy feed points at the legacy repo's zip" \
        file_has "$out/legacy-appcast-item.xml" "url=\"$(legacy_zip_url 1.0.0)\""
    check "the legacy feed keeps the legacy feed link" \
        file_has "$out/legacy-appcast.xml" '<link>https://raw.githubusercontent.com/example-owner/example-releases/main/appcast.xml</link>'
    check "the plan creates the release in the Kite repo" plan_has "$out" "--repo $MAIN_REPO --verify-tag"
    check "the plan clones the legacy repo" plan_has "$out" "git clone --quiet $remote"
    check "the plan creates the legacy main on its first run" plan_has "$out" "push --quiet -u origin main"
    check "the plan creates the legacy release with the zip" \
        plan_has "$out" "gh release create v1.0.0 $out/Kite-1.0.0-macOS.zip --repo $LEGACY_REPO --target main"
    check "the plan copies the legacy feed into the checkout" plan_has "$out" "cp $out/legacy-appcast.xml"
    check "the plan pushes the legacy feed" plan_has "$out" "push --quiet origin main"
    main=$(plan_line "$out" "--repo $MAIN_REPO")
    legacy=$(plan_line "$out" "--repo $LEGACY_REPO")
    check "the Kite repo release comes before the legacy release" test "$main" -gt 0 -a "$main" -lt "$legacy"
    check "the bridge plan tags before both releases" test "$(plan_line "$out" "refs/tags/v1.0.0")" -lt "$main"
}

# A zip with an AppleDouble entry (as 0.1.7's had) stops the run after the zip: no image, appcast or publish plan.
test_appledouble_zip_refused() {
    local out="$root/build/dist/1.0.0"
    rm -f "$work/calls"
    STUB_DITTO_APPLEDOUBLE=1 run_dist 1 "a zip with an AppleDouble entry fails the run" dist 1.0.0 --dry-run
    check "the refusal names the AppleDouble entry" out_has "AppleDouble entries"
    check "the run says the zip must not be released" out_has "the zip failed its check"
    check "no disk image, appcast or plan after the failed zip check" \
        test ! -e "$out/Kite-1.0.0.dmg" -a ! -e "$out/appcast.xml" -a ! -e "$out/publish-plan.txt"
    check "nothing is published after the failed zip check" calls_lack '^(gh |hdiutil )'
    rm -rf "$out"
}

test_dry_run_current_version() {
    rm -f "$work/calls"
    run_dist 0 "the dry run of the current version 0.1.0 exits 0" dist 0.1.0 --dry-run
    check "it builds 0.1.0 with the next build number" calls_have '^xcodebuild .*MARKETING_VERSION=0.1.0 CURRENT_PROJECT_VERSION=3'
    rm -rf "$root/build/dist/0.1.0"
}

# A legacy checkout with history: while the legacy repo is set and the Kite repo has no feed yet, the new feed starts
# from it (full history); without the legacy repo it is ignored.
test_dry_run_with_checkout() {
    local checkout="$root/build/dist/Kite-releases" out="$root/build/dist/1.0.0"
    mkdir -p "$checkout" && "$real_git" -C "$checkout" init --quiet
    add 0 "a local feed with 0.9.0 is prepared" 0.9.0 1 local.xml --signature b2xk
    cp "$work/local.xml" "$checkout/appcast.xml"
    TEST_CONF="$work/bridge.conf" run_dist 0 "a bridge dry run starts from the legacy checkout's feed" dist 1.0.0 --dry-run
    check "the would-be Kite feed keeps 0.9.0 and adds 1.0.0" items_are "$out/appcast.xml" "0.9.0/1 1.0.0/3"
    check "the would-be legacy feed keeps 0.9.0 and adds 1.0.0" items_are "$out/legacy-appcast.xml" "0.9.0/1 1.0.0/3"
    check "the old item keeps its legacy zip URL" file_has "$out/appcast.xml" 'url="https://example.invalid/v0.9.0/Kite.zip"'
    check "the plan fetches instead of cloning" plan_has "$out" "git -C $checkout fetch --quiet origin"
    check "the local feed is not changed" cmp -s "$work/local.xml" "$checkout/appcast.xml"
    run_dist 0 "a dry run without the legacy repo exits 0" dist 1.0.0 --dry-run
    check "without the legacy repo the checkout's feed is not used" items_are "$out/appcast.xml" "1.0.0/3"
    add 0 "a local feed with 1.0.0 is prepared" 1.0.0 2 local-same.xml --signature b2xk
    cp "$work/local-same.xml" "$checkout/appcast.xml"
    TEST_CONF="$work/bridge.conf" run_dist 1 "a dry run of a version already in the feed is refused" dist 1.0.0 --dry-run
    rm -rf "$checkout"
}

test_real_run_guards() {
    rm -f "$work/calls"
    touch "$root/untracked.txt"
    run_dist 1 "a real run refuses a dirty tree" dist 1.0.0
    check "the refusal says the tree is not clean" out_has "working tree is not clean"
    rm -f "$root/untracked.txt"
    mkdir -p "$root/docs/design" "$(release_dir "$MAIN_REPO" v1.0.0)"
    echo design > "$root/docs/design/a.pen"
    run_dist 1 "a dirty file under docs/design passes the tree check" dist 1.0.0
    check "it got past the tree check" out_lacks "working tree is not clean"
    check "it reached the release check" out_has "exists already in $MAIN_REPO"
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
    run_dist 1 "a real run refuses an existing release" dist 1.0.0
    rm -rf "$gh_store"
    "$real_git" -C "$root" checkout --quiet -b side
    run_dist 1 "a real run on another branch is refused" dist 1.0.0
    check "that refusal names the releases branch" out_has "a release is committed on main"
    "$real_git" -C "$root" checkout --quiet main && "$real_git" -C "$root" branch --quiet -D side
    "$real_git" -C "$root" remote set-url origin https://github.com/example-owner/other-app.git
    run_dist 1 "a real run whose origin is another repo is refused" dist 1.0.0
    check "that refusal names the releases repo" out_has "git remote origin of $root is not $MAIN_REPO"
    "$real_git" -C "$root" remote set-url origin https://github.com/example-owner/example-app.git
    "$real_git" -C "$root" tag v1.0.0
    run_dist 1 "a real run refuses an existing local tag" dist 1.0.0
    check "that refusal names the tag" out_has "tag v1.0.0 exists already in $root"
    "$real_git" -C "$root" tag -d v1.0.0 > /dev/null
    mkdir -p "$(release_dir "$LEGACY_REPO" v1.0.0)"
    TEST_CONF="$work/bridge.conf" run_dist 1 "a bridge run refuses a release that exists in the legacy repo" dist 1.0.0
    check "that refusal names the legacy repo" out_has "exists already in $LEGACY_REPO"
    check "nothing was built by the refused runs" calls_lack '^xcodebuild'
    rm -rf "$gh_store" "$root/build/dist/Kite-releases" "$root/build/dist/feed"
}

# feed_signed <feed>: one sparkle-signatures block at the end that verifies with the project's public key.
feed_signed() {
    local signature
    signature=$("${dist_tool[@]}" feed-signature "$1" "$work/signed-part") \
        && python3 -I "$script_dir/ed25519-verify.py" "$TEST_FEED_PUBLIC_KEY" "$signature" "$work/signed-part" > /dev/null
}

remote_feed() { "$real_git" --git-dir "$remote" show main:appcast.xml > "$work/remote-feed.xml" 2>/dev/null; }
remote_commits() { "$real_git" --git-dir "$remote" rev-list --count main; }

# The bridge release 1.0.0: published to the Kite repo (zip + feed assets) and to the legacy repo the old way.
test_first_real_run() {
    local main_feed create legacy_create start push
    rm -f "$work/calls"
    STUB_SPCTL=accept TEST_CONF="$work/bridge.conf" run_dist 0 "the first (bridge) real run exits 0" dist 1.0.0
    check "it signs with the secure timestamp" calls_have '^codesign --force --sign 1{40} --options runtime --timestamp( |$)'
    check "it notarizes with the keychain profile" calls_have '^xcrun notarytool submit .* --keychain-profile test-profile'
    check "it signs the zip for Sparkle" calls_have '^sign_update --account test-account .*/build/dist/1.0.0/Kite-1.0.0-macOS.zip'
    check "it reads the latest release of the Kite repo" calls_have "^gh release view --repo $MAIN_REPO --json tagName"
    check "it says the feed starts from the legacy feed" out_has "has no release yet: the feed starts from the legacy feed"
    check "the bridge real run has twelve steps" out_has '^==> dist \[12/12\] Publish v1.0.0 to the legacy repo'
    check "the first real run checks the package as notarized, with no previous app" \
        calls_have '^release-checks package .*/Kite-1.0.0-macOS.zip .*/Kite-1.0.0.dmg --item .* --version 1.0.0 --build 3 --notarized$'
    check "the first real run says there is no previous app" out_has 'no previous app to compare'
    check "the checks run before the release commit" \
        test "$(call_line '^release-checks package')" -lt "$(call_line '^git .* commit ')"
    check "the smoke launch runs before the release commit" \
        test "$(call_line '^smoke-launch ')" -lt "$(call_line '^git .* commit ')"
    main_feed="$(release_dir "$MAIN_REPO" v1.0.0)/appcast.xml"
    check "the Kite repo release has the zip" test -f "$(release_dir "$MAIN_REPO" v1.0.0)/Kite-1.0.0-macOS.zip"
    check "the Kite repo release has the disk image" test -f "$(release_dir "$MAIN_REPO" v1.0.0)/Kite-1.0.0.dmg"
    check "the real run checks the notarized zip (staple and spctl of the unzipped app)" \
        out_has "zip check passed for .*/Kite-1.0.0-macOS.zip (.*is stapled and passes spctl)"
    check "the image is signed with the secure timestamp" calls_have '^codesign --force --sign 1{40} --timestamp .*/Kite-1.0.0.dmg$'
    check "the image is notarized with the keychain profile" \
        calls_have '^xcrun notarytool submit .*/Kite-1.0.0.dmg --keychain-profile test-profile'
    check "the image is stapled" calls_have '^xcrun stapler staple .*/Kite-1.0.0.dmg$'
    check "the image is notarized before the release is created" \
        test "$(call_line 'notarytool submit .*Kite-1.0.0.dmg')" -lt "$(call_line '^gh release create')"
    check "the legacy release has no disk image" test ! -e "$(release_dir "$LEGACY_REPO" v1.0.0)/Kite-1.0.0.dmg"
    check "the Kite repo release has the feed with the signed 1.0.0 item" items_are "$main_feed" "1.0.0/3"
    check "that feed carries sign_update's signature" file_has "$main_feed" 'edSignature="dGVzdC1zaWc="'
    check "it signs the feed with the Kite account" calls_have '^sign_update --account test-account .*/build/dist/1.0.0/appcast.xml$'
    check "the published feed is signed with the project's key (SURequireSignedFeed ready)" feed_signed "$main_feed"
    check "it says the feed signature was checked" out_has "appcast.xml is signed (sparkle-signatures, verified"
    check "that feed's enclosure is the Kite repo's zip" file_has "$main_feed" "url=\"$(main_zip_url 1.0.0)\""
    check "the Kite repo release is the latest" test "$(latest_tag "$MAIN_REPO")" = v1.0.0
    check "the Kite repo release is marked latest" calls_have "^gh release create v1.0.0 .* --repo $MAIN_REPO --verify-tag .*--latest"
    create=$(call_line "^gh release create v1.0.0 .* --repo $MAIN_REPO ")
    check "the tag is pushed before the release is created" \
        test "$(call_line '^git .* push --quiet origin refs/tags/v1.0.0')" -gt 0 -a "$(call_line 'refs/tags/v1.0.0')" -lt "$create"
    check_release_commit 1.0.0 3
    start=$(call_line '^git .* push --quiet -u origin main')
    legacy_create=$(call_line "^gh release create v1.0.0 .* --repo $LEGACY_REPO --target main")
    push=$(call_line '^git .* push --quiet origin main')
    check "the Kite repo release comes before the legacy publish" test "$create" -gt 0 -a "$create" -lt "$start"
    check "the legacy main is created before the legacy release" test "$start" -gt 0 -a "$start" -lt "$legacy_create"
    check "the legacy feed item is pushed after the legacy release" test "$legacy_create" -gt 0 -a "$legacy_create" -lt "$push"
    check "the legacy release has the zip" test -f "$(release_dir "$LEGACY_REPO" v1.0.0)/Kite-1.0.0-macOS.zip"
    check "the legacy origin has main with the feed" remote_feed
    check "the pushed legacy feed has the signed 1.0.0 item" items_are "$work/remote-feed.xml" "1.0.0/3"
    check "the pushed legacy feed is signed too" feed_signed "$work/remote-feed.xml"
    check "the pushed legacy item points at the legacy zip" file_has "$work/remote-feed.xml" "url=\"$(legacy_zip_url 1.0.0)\""
    check "the legacy main has the empty feed and the item commits" test "$(remote_commits)" -eq 2
    check "project.yml has the new version" file_has "$root/project.yml" 'MARKETING_VERSION: "1.0.0"'
    check "project.yml has the new build number" file_has "$root/project.yml" 'CURRENT_PROJECT_VERSION: "3"'
}

# check_release_commit <version> <build>: HEAD is the release commit (project.yml only), the source remote has tag
# v<version> on it (annotated) and no branch: only the tag was pushed.
check_release_commit() {
    local tagged
    check "HEAD is the release commit of $1" test "$("$real_git" -C "$root" log -1 --format=%s)" = "chore(release): Kite $1 (build $2)"
    check "the release commit of $1 holds only project.yml" test "$("$real_git" -C "$root" show --name-only --format= HEAD)" = project.yml
    check "the tree is clean after the release of $1" test -z "$("$real_git" -C "$root" status --porcelain)"
    tagged=$("$real_git" --git-dir "$app_remote" rev-parse --verify --quiet "refs/tags/v$1^{commit}")
    check "the pushed tag v$1 names the release commit" test "$tagged" = "$("$real_git" -C "$root" rev-parse HEAD)"
    check "the pushed tag v$1 is annotated" test "$("$real_git" --git-dir "$app_remote" cat-file -t "refs/tags/v$1")" = tag
    check "the tagged commit carries version $1" \
        sh -c "'$real_git' --git-dir '$app_remote' show 'v$1:project.yml' | grep -q 'MARKETING_VERSION: \"$1\"'"
    check "no branch was pushed to the source remote" test -z "$("$real_git" --git-dir "$app_remote" for-each-ref refs/heads)"
}

# After the bridge (legacy repo unset): only the Kite repo; the feed comes from its latest release's asset.
test_second_real_run() {
    local feed commits
    commits=$(remote_commits)
    run_dist 1 "the same version again is refused" dist 1.0.0
    rm -f "$work/calls"
    STUB_SPCTL=accept run_dist 0 "the second real run exits 0" dist 1.1.0
    check "the second real run has ten steps" out_has '^==> dist \[10/10\] Publish v1.1.0 to example-owner/example-app'
    check "it downloads the zip of the latest release (the previous app)" \
        calls_have "^gh release download v1.0.0 --repo $MAIN_REPO --pattern \\*.zip --dir .*/build/dist/previous/download --clobber"
    check "the previous app is extracted" test -d "$root/build/dist/previous/Kite.app/Contents/MacOS"
    check "the previous app is 1.0.0" \
        test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$root/build/dist/previous/Kite.app/Contents/Info.plist")" = 1.0.0
    check "the package checks compare with the previous app" \
        calls_have "^release-checks package .* --previous-app $root/build/dist/previous/Kite.app --notarized\$"
    check "it downloads the feed of the latest release" \
        calls_have "^gh release download v1.0.0 --repo $MAIN_REPO --pattern appcast.xml --dir .*/build/dist/feed --clobber"
    feed="$(release_dir "$MAIN_REPO" v1.1.0)/appcast.xml"
    check "the new release's feed has both items in order" items_are "$feed" "1.0.0/3 1.1.0/4"
    check "the new item points at the Kite repo's zip" file_has "$feed" "url=\"$(main_zip_url 1.1.0)\""
    check "the new feed (from a signed one) is signed again, with one signature" feed_signed "$feed"
    check "the new release is the latest" test "$(latest_tag "$MAIN_REPO")" = v1.1.0
    check "nothing names the legacy repo" calls_lack "$LEGACY_REPO"
    check "the only push is the tag" sh -c "! grep -E '^git .* push ' '$work/calls' | grep -qv ' push --quiet origin refs/tags/v1.1.0$'"
    check_release_commit 1.1.0 4
    check "the legacy main is unchanged" test "$(remote_commits)" -eq "$commits"
    check "no legacy release v1.1.0" test ! -e "$(release_dir "$LEGACY_REPO" v1.1.0)"
    check "project.yml has 1.1.0" file_has "$root/project.yml" 'MARKETING_VERSION: "1.1.0"'
}

# A latest release without appcast.xml would drop the feed's history: refused before the build.
test_latest_release_without_feed() {
    local latest
    latest=$(release_dir "$MAIN_REPO" v1.1.0)
    mv "$latest/appcast.xml" "$work/appcast-aside.xml"
    rm -f "$work/calls"
    run_dist 1 "a latest release without appcast.xml is refused" dist 1.2.0
    check "the refusal names the missing feed" out_has "cannot download appcast.xml of the latest release v1.1.0"
    check "nothing was built or published after that refusal" calls_lack '^(xcodebuild|gh release create)'
    mv "$work/appcast-aside.xml" "$latest/appcast.xml"
}

# The existing legacy checkout is accepted when url.insteadOf rewrites its origin (the configured URL or the same
# GitHub repo in another form matches) and refused when it is a clone of another repo. Each accepted run stops at the
# legacy release check (a fake v1.2.0 there), after prepare_checkout fetched through the rewritten URL.
test_checkout_origin_identity() {
    local checkout="$root/build/dist/Kite-releases" github=https://github.com/example-owner/example-releases.git
    mkdir -p "$(release_dir "$LEGACY_REPO" v1.2.0)"
    cp "$GIT_CONFIG_GLOBAL" "$work/gitconfig-before"
    "$real_git" config --global "url.file://$remote.insteadOf" "$remote"
    TEST_CONF="$work/bridge.conf" run_dist 1 "a checkout whose origin insteadOf rewrites is accepted" dist 1.2.0
    check "it got past the clone check (configured URL)" out_has "exists already"
    cp "$work/gitconfig-before" "$GIT_CONFIG_GLOBAL"
    "$real_git" -C "$checkout" remote set-url origin "$github"
    "$real_git" config --global "url.$remote.insteadOf" "$github"
    TEST_LEGACY_REMOTE=git@github.com:Example-Owner/example-releases TEST_CONF="$work/bridge.conf" \
        run_dist 1 "an https checkout of the ssh-form legacy repo is accepted" dist 1.2.0
    check "it got past the clone check (ssh vs https)" out_has "exists already"
    TEST_LEGACY_REMOTE=git@github.com:example-owner/other-releases.git TEST_CONF="$work/bridge.conf" \
        run_dist 1 "a checkout of another repo is refused" dist 1.2.0
    check "the refusal says it is not a clone" out_has "is not a clone of git@github.com:example-owner/other-releases.git"
    "$real_git" -C "$checkout" remote set-url origin "$remote"
    cp "$work/gitconfig-before" "$GIT_CONFIG_GLOBAL"
    rm -rf "$(release_dir "$LEGACY_REPO" v1.2.0)"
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
    check "it made the zip" test -e "$out/Kite-1.1.0-macOS.zip"
    check "it made the disk image" test -e "$out/Kite-1.1.0.dmg"
    check "it prints the image notarize command" out_has "notarize-dmg $out/Kite-1.1.0.dmg --keychain-profile test-profile"
    check "it prints the notarize command" out_has "notarize $out/Kite.app $out/Kite-1.1.0-macOS.zip --keychain-profile test-profile"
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
    check "it made the final zip" test -e "$out/Kite-1.1.0-macOS.zip"
    check "it notarizes the disk image" calls_have '^xcrun notarytool submit .*/Kite-1.1.0.dmg '
    check "it staples the disk image" calls_have '^xcrun stapler staple .*/Kite-1.1.0.dmg$' 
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
    local release feed_dir="$root/build/dist/feed"
    release=$(release_dir "$MAIN_REPO" v1.1.0)
    rm -f "$work/calls"
    mv "$release" "$work/release-aside"
    run_dist 1 "republish of a version without a release is refused" dist 1.1.0 --republish
    check "the refusal says there is no release to republish" out_has "no release v1.1.0 in $MAIN_REPO to republish"
    mv "$work/release-aside" "$release"
    project_yml "$root/project.yml" 1.1.0 3
    "$real_git" -C "$root" commit --quiet -am "build number behind the feed"
    run_dist 1 "republish with a build not greater than the feed's is refused" dist 1.1.0 --republish
    check "the refusal names the feed's build" out_has "build 4 is not greater than build 4 in the feed"
    "$real_git" -C "$root" reset --quiet --hard HEAD~1
    mv "$feed_dir" "$work/feed-aside"
    run_dist 1 "a republish dry run without the local feed is refused" dist 1.1.0 --republish --dry-run
    mv "$work/feed-aside" "$feed_dir"
    TEST_CONF="$work/bridge.conf" run_dist 1 "a bridge republish whose legacy feed lacks the version is refused" \
        dist 1.1.0 --republish --dry-run
    check "that refusal names the legacy feed" out_has "legacy feed:"
    check "nothing was built or uploaded by the refused republishes" calls_lack '^(xcodebuild|gh release (upload|create))'
}

test_republish_dry_run() {
    local out="$root/build/dist/1.1.0" feed="$root/build/dist/feed/appcast.xml"
    cp "$root/project.yml" "$work/project-before.yml"
    cp "$feed" "$work/feed-before.xml"
    rm -f "$work/calls"
    run_dist 0 "the republish dry run exits 0" dist 1.1.0 --republish --dry-run
    check "it builds 1.1.0 with build 5" calls_have '^xcodebuild .*MARKETING_VERSION=1.1.0 CURRENT_PROJECT_VERSION=5'
    check "it says what it replaces" out_has "replaces the zip of release v1.1.0 and its feed item (build 4) with build 5"
    check "the republish dry run runs no gh or git" calls_lack '^(gh |git )'
    check "the would-be feed replaces the 1.1.0 item" items_are "$out/appcast.xml" "1.0.0/3 1.1.0/5"
    check "the plan uploads the zip and the feed to the existing release with --clobber" plan_has "$out" \
        "gh release upload v1.1.0 $out/Kite-1.1.0-macOS.zip $out/Kite-1.1.0.dmg $out/appcast.xml --repo $MAIN_REPO --clobber"
    check "the plan creates no release" plan_lacks "$out" "release create"
    check "the plan pushes nothing" sh -c "! grep -q '^  git ' '$out/publish-plan.txt'"
    check "the republish dry run leaves project.yml" cmp -s "$work/project-before.yml" "$root/project.yml"
    check "the republish dry run leaves the local feed" cmp -s "$work/feed-before.xml" "$feed"
}

test_republish_real_run() {
    local feed upload
    rm -f "$work/calls"
    STUB_SPCTL=accept run_dist 0 "the republish real run exits 0" dist 1.1.0 --republish
    check "gh uploads the zip and the feed to the existing release with --clobber" \
        calls_have "^gh release upload v1\.1\.0 .*/build/dist/1\.1\.0/Kite-1\.1\.0-macOS\.zip .*/build/dist/1\.1\.0/Kite-1\.1\.0\.dmg .*/build/dist/1\.1\.0/appcast\.xml --repo $MAIN_REPO --clobber$"
    check "gh never creates a release" calls_lack '^gh release create'
    check "no git command runs but the tree check (no tag, no push)" only_status_git
    upload=$(call_line '^gh release upload ')
    check "the feed was fetched before the upload" test "$(call_line '^gh release download v1.1.0 ')" -lt "$upload"
    feed="$(release_dir "$MAIN_REPO" v1.1.0)/appcast.xml"
    check "the release's feed has exactly one 1.1.0 item, now build 5" items_are "$feed" "1.0.0/3 1.1.0/5"
    check "the new item carries sign_update's signature" file_has "$feed" 'edSignature="dGVzdC1zaWc="'
    check "the new item's length is the new zip's size" \
        zip_length_matches "$feed" "$(release_dir "$MAIN_REPO" v1.1.0)/Kite-1.1.0-macOS.zip"
    check "the release notes name the new build" calls_have '^gh release edit v1\.1\.0 .*--notes Kite 1\.1\.0 \(build 5\)'
    check "project.yml keeps 1.1.0" file_has "$root/project.yml" 'MARKETING_VERSION: "1.1.0"'
    check "project.yml has build 5" file_has "$root/project.yml" 'CURRENT_PROJECT_VERSION: "5"'
    check "the user is told it was republished" out_has "republished v1.1.0 as build 5"
}

write_stubs
guard_stubs
setup_repos || { echo "test-dist: cannot set up the fake repos" >&2; exit 1; }
# A failed release check or smoke launch stops the run before the commit, the tag and any gh release.
test_release_checks_stop() {
    local variable
    for variable in STUB_CHECKS_FAIL STUB_SMOKE_FAIL; do
        rm -f "$work/calls"
        cp "$root/project.yml" "$work/project-before.yml"
        export "$variable=1"
        STUB_SPCTL=accept run_dist 1 "$variable stops the real run" dist 1.5.0
        unset "$variable"
        check "$variable: the run says nothing was published" out_has 'nothing was published'
        check "$variable: no commit, tag or push" calls_lack '^git .* (commit|tag|push) '
        check "$variable: no gh release create or upload" calls_lack '^gh release (create|upload)'
        check "$variable: project.yml is unchanged" cmp -s "$work/project-before.yml" "$root/project.yml"
    done
}

# A feed signed with a key other than the project's SUPublicEDKey stops the run before anything is published.
test_wrong_feed_key_stops() {
    rm -f "$work/calls"
    cp "$root/project.yml" "$work/project-before.yml"
    STUB_FEED_SIGNATURE=wrong STUB_SPCTL=accept run_dist 1 "a feed signed with another key stops the real run" dist 1.5.0
    check "the refusal names the public key" out_has "does not verify with KITE_SPARKLE_PUBLIC_KEY"
    check "a wrong feed key: no commit, tag or push" calls_lack '^git .* (commit|tag|push) '
    check "a wrong feed key: no gh release create or upload" calls_lack '^gh release (create|upload)'
    check "a wrong feed key: project.yml is unchanged" cmp -s "$work/project-before.yml" "$root/project.yml"
}

# A configured legacy repo that is archived (Kite-releases after 0.1.7) is refused before its checkout.
test_archived_legacy_repo() {
    mkdir -p "$gh_store/${LEGACY_REPO//\//_}"
    touch "$gh_store/${LEGACY_REPO//\//_}/archived"
    rm -f "$work/calls"
    TEST_CONF="$work/bridge.conf" run_dist 1 "a bridge run refuses an archived legacy repo" dist 1.5.0
    check "the refusal says the legacy repo is archived" out_has "the legacy repo $LEGACY_REPO is archived"
    check "the refusal says which lines to remove" out_has 'remove KITE_LEGACY_RELEASES_REPO and KITE_LEGACY_RELEASES_BRANCH'
    check "it asked gh whether the repo is archived" calls_have "^gh repo view $LEGACY_REPO --json isArchived"
    check "nothing was cloned or built after that refusal" calls_lack '^(git clone|xcodebuild)'
    rm -f "$gh_store/${LEGACY_REPO//\//_}/archived"
}

# The repo's own dist.conf: the bridge lines are gone (Kite-releases is archived); the probe's legacy feed stays.
test_repo_conf_without_legacy() {
    check "dist.conf no longer sets KITE_LEGACY_RELEASES_REPO" sh -c "! grep -q '^KITE_LEGACY_RELEASES_REPO=' '$script_dir/dist.conf'"
    check "dist.conf no longer sets KITE_LEGACY_RELEASES_BRANCH" sh -c "! grep -q '^KITE_LEGACY_RELEASES_BRANCH=' '$script_dir/dist.conf'"
    check "dist.conf names the legacy feed for the probe" grep -q '^KITE_LEGACY_FEED_URL=https://' "$script_dir/dist.conf"
    check "dist.conf names the legacy feed's version" grep -qE '^KITE_LEGACY_FEED_VERSION=[0-9]+\.[0-9]+\.[0-9]+$' "$script_dir/dist.conf"
}

test_project_setting
test_repo_conf_without_legacy
test_dist_arguments
test_team_id
test_feed_url
test_dry_run
test_dry_run_bridge
test_appledouble_zip_refused
test_dry_run_current_version
test_dry_run_with_checkout
test_real_run_guards
test_first_real_run
test_second_real_run
test_latest_release_without_feed
test_release_checks_stop
test_wrong_feed_key_stops
test_archived_legacy_repo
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
