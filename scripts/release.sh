#!/bin/bash
# Interactive release of Kite (`make release`): asks for the version, then runs scripts/dist.sh dist and commits the
# version and build number that dist writes into project.yml. Style of Burrow's release.sh; all the real work is dist.sh.
#
# Usage:
#   scripts/release.sh [--dry-run]
#       1. Prints the version in project.yml and the latest released version, and suggests the next one.
#          The latest released version is the highest vX.Y.Z tag of the releases repo (KITE_RELEASES_REPO in
#          dist.conf) and, while it is set, of the legacy repo (KITE_LEGACY_RELEASES_REPO, the bridge release),
#          read online and read-only with `git ls-remote --tags --refs` (15 s timeout each, no prompt).
#          If that fails (offline) it prints "could not reach <repo>; using the local copy" and uses the highest
#          version in the local feeds, build/dist/feed/appcast.xml (the last real run's download) and
#          build/dist/Kite-releases/appcast.xml (the legacy clone). No tag and no item means nothing was
#          released yet ("none yet"), and the suggestion is project.yml's version (first release). Otherwise the
#          suggestion is the next patch of the higher of the two (0.1.2 -> 0.1.3). If the latest release is higher
#          than project.yml, it says project.yml is behind (commit the last release's project.yml).
#          This is a script on your Mac, not the app: the app's no-network rule is unchanged.
#       2. Prompts `Version [suggested]:` (Enter accepts); the version must pass dist-tool.py check-version (x.y.z,
#          not lower than project.yml's) and must not be lower than the latest release. Three bad answers end the
#          run with status 2.
#          Republish: a version equal to the latest release is not refused. The build number is still project.yml's
#          + 1; if a local feed (build/dist/feed, else build/dist/Kite-releases) has that version's item and its build is not
#          lower, the run stops. Otherwise it prints "v<v> is already released (build <n>)" and asks
#          `Republish v<v> (build <n>) as build <m>? [y/N]` (Enter = No; only y or yes goes on). dist.sh then runs
#          with --republish: the zip and appcast.xml of the existing release are replaced (`gh release upload
#          --clobber`, no new release, no tag change; the feed item of that version is replaced), after the same
#          checks on the fetched feed.
#       3. Refuses a working tree with changes outside docs/design/ (dist.sh commits project.yml). Then the gate
#          binding (brief RELCHECK item 2): HEAD needs a passing local gate record (scripts/gate-local.sh), found by
#          scripts/gate-record.sh: the record of HEAD, or of an ancestor when only project.yml's version and build
#          lines changed since (the release commit of dist.sh). A real run without one stops here; a dry run warns.
#       4. Shows version, build number, releases repo and the legacy repo (if set), and asks `Publish Kite <v> to <repo>? [y/N]`
#          (`Republish ...` for a republish); only y or yes goes on.
#       5. Runs `scripts/dist.sh dist <v> [--republish]`. A new release: dist.sh itself commits project.yml as
#          `chore(release): Kite <v> (build <n>)` and pushes only the tag v<v> on that commit (the release's tag
#          names the commit that carries the version); release.sh commits only if project.yml is still changed.
#          A republish: release.sh commits project.yml as `(build <n>, republish)` (the tag does not move).
#          It does not push the branch; the source repo is yours to push.
#       6. Real run only: the post-publish feed probe (scripts/feed-probe.sh): the SUFeedURL of the built app
#          (build/dist/<v>/Kite.app) answers 200 and offers <v> and the new build, its enclosure downloads with the
#          feed's length, its sparkle:edSignature verifies with the SUPublicEDKey of the previous published app
#          (build/dist/previous/Kite.app, which dist.sh downloaded; the new app's key only for a first release), the
#          download passes the zip check, and KITE_LEGACY_FEED_URL in dist.conf (if set) still offers
#          KITE_LEGACY_FEED_VERSION with an enclosure that answers 200. A failed probe still commits project.yml (the
#          release is out), then ends with status 1.
#       --dry-run: passed to dist.sh (no network, nothing notarized or published); no commit, no feed probe.
#   Answers are read from stdin, so piped input works when stdin is not a terminal.
#   Output: numbered step headers ("==> release [n/total] ..."); every question is a "▶ <hint>" line (with the
#   suggested default) and the bell; green success with the release URL, yellow warnings, red errors on stderr.
#   Colors only on a terminal with NO_COLOR unset (scripts/lib/term-style.sh), plain text otherwise.
# Overrides (tests): KITE_DIST_ROOT (repo root), KITE_DIST_CONF (config file), KITE_RELEASE_DIST (the dist script),
# KITE_RELEASE_LS_REMOTE (a script run as `<script> <repo url>` instead of git ls-remote; tests never use the network),
# KITE_RELEASE_PROBE (the feed probe script), KITE_GATE_BUILD_DIR (the folder of gate-results/, for gate-record.sh).
# Exit status: 0 on success, 1 on a refusal or a failed step, 2 on bad arguments or three bad versions.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=${KITE_DIST_ROOT:-$(dirname "$script_dir")}
conf=${KITE_DIST_CONF:-$script_dir/dist.conf}
dist_script=${KITE_RELEASE_DIST:-$script_dir/dist.sh}
probe_script=${KITE_RELEASE_PROBE:-$script_dir/feed-probe.sh}

readonly APP_NAME=Kite
readonly PROJECT_FILE=project.yml
readonly MAX_TRIES=3
readonly MAIN_FEED="$root/build/dist/feed/appcast.xml"
readonly LEGACY_FEED="$root/build/dist/$APP_NAME-releases/appcast.xml"
readonly DIST_TOOL=(python3 -I "$script_dir/dist-tool.py")
readonly LS_REMOTE_TIMEOUT=15
readonly BUILD_NUMBER=(python3 -I "$script_dir/build-number.py")
readonly DIST_OUT="$root/build/dist"

# shellcheck source-path=SCRIPTDIR source=lib/term-style.sh
. "$script_dir/lib/term-style.sh"

die() { style_error "release: $1"; exit "${2:-1}"; }

# The highest shortVersionString in the local feeds, or nothing.
latest_released() {
    local feed
    for feed in "$MAIN_FEED" "$LEGACY_FEED"; do
        [ -f "$feed" ] || continue
        sed -n 's/.*<sparkle:shortVersionString>\([0-9][0-9.]*\)<\/sparkle:shortVersionString>.*/\1/p' "$feed"
    done | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1
}

# online_latest: the highest released version of the releases repo and the legacy repo (if set); false if one of them
# cannot be reached.
online_latest() {
    local main legacy=""
    main=$(remote_latest "$repo") || return 1
    if [ -n "$legacy_repo" ]; then
        legacy=$(remote_latest "$legacy_repo") || return 1
    fi
    if [ -z "$main" ] || [ -z "$legacy" ]; then echo "$main$legacy"; else higher "$main" "$legacy"; fi
}

# remote_latest <repo>: prints the highest released version from the repo's tags, nothing if there is no version
# tag; false if the repo cannot be reached within LS_REMOTE_TIMEOUT seconds.
remote_latest() {
    local url="https://github.com/$1.git" listing="$TMPDIR_RELEASE/tags" waited=0 pid
    if [ -n "${KITE_RELEASE_LS_REMOTE:-}" ]; then
        "$KITE_RELEASE_LS_REMOTE" "$url" > "$listing" 2> /dev/null &
    else
        GIT_TERMINAL_PROMPT=0 git ls-remote --tags --refs "$url" > "$listing" 2> /dev/null &
    fi
    pid=$!
    while kill -0 "$pid" 2> /dev/null; do
        if [ "$waited" -ge "$((LS_REMOTE_TIMEOUT * 10))" ]; then
            kill "$pid" 2> /dev/null
            wait "$pid" 2> /dev/null
            return 1
        fi
        sleep 0.1
        waited=$((waited + 1))
    done
    wait "$pid" || return 1
    "${DIST_TOOL[@]}" latest-tag < "$listing"
}

# next_patch <x.y.z>
next_patch() {
    local IFS=.
    # shellcheck disable=SC2086  # split on dots on purpose
    set -- $1
    echo "$1.$2.$(($3 + 1))"
}

# higher <a> <b>: the higher of two x.y.z versions.
higher() { if "${DIST_TOOL[@]}" check-version "$1" "$2" > /dev/null 2>&1; then echo "$1"; else echo "$2"; fi; }

# ask <hint> <prompt>: prints the marked prompt (bell on a terminal), reads one line into $answer; false at end of
# input.
ask() {
    style_prompt "$1" "$2"
    IFS= read -r answer || { echo; return 1; }
}

choose_version() { # <current> <suggested> [<latest release>]: sets $version
    local tries=0
    version=""
    while [ -z "$version" ]; do
        [ "$tries" -lt "$MAX_TRIES" ] || die "no valid version after $MAX_TRIES tries" 2
        tries=$((tries + 1))
        ask "Enter the new version (Enter = $2)" "Version [$2]: " || die "no version given" 2
        [ -n "$answer" ] || answer=$2
        "${DIST_TOOL[@]}" check-version "$answer" "$1" || continue
        if [ -n "${3:-}" ] && ! "${DIST_TOOL[@]}" check-version "$answer" "$3" > /dev/null 2>&1; then
            style_error "release: version $answer is lower than the latest release $3"
            continue
        fi
        version=$answer
    done
}

# confirm_republish <version> <build>: the version equals the latest release. Reads the published build from the local
# feed (refuses a new build that is not greater), then asks; default No. dist.sh checks the fetched feed again.
confirm_republish() {
    local published="" feed
    for feed in "$MAIN_FEED" "$LEGACY_FEED"; do
        [ -z "$published" ] && [ -f "$feed" ] || continue
        published=$("${DIST_TOOL[@]}" feed-build "$feed" "$1" 2> /dev/null) || published=""
    done
    if [ -n "$published" ]; then
        [ "$2" -gt "$published" ] || die "v$1 is already released as build $published; build $2 ($PROJECT_FILE + 1) is not greater, so Sparkle would not offer it"
    else
        style_warn "release: the local feeds have no item of $1; dist.sh checks the build on the fetched feed"
        published="unknown"
    fi
    style_warn "release: v$1 is already released (build $published)"
    ask "Republish $1 as build $2, replacing the zip and the feed item? (Enter = No)" \
        "Republish v$1 (build $published) as build $2? [y/N] " || die "no answer; nothing published"
    case "$answer" in y | Y | yes | YES | Yes) ;; *) die "not confirmed; nothing published" ;; esac
}

commit_release() { # <version> <repo> <suffix of the build part, e.g. ", republish">
    local build tag="v$1"
    build=$("${BUILD_NUMBER[@]}" current "$root/$PROJECT_FILE") || exit 1
    if git -C "$root" diff --quiet HEAD -- "$PROJECT_FILE"; then
        echo "release: dist.sh committed $PROJECT_FILE and pushed tag $tag on that commit"
    else
        git -C "$root" add "$PROJECT_FILE" || die "git add failed"
        git -C "$root" commit --quiet -m "chore(release): $APP_NAME $1 (build $build${3:-})" \
            || die "dist succeeded but the commit of $PROJECT_FILE failed; commit it by hand"
    fi
    style_ok "release: released $tag: https://github.com/$2/releases/tag/$tag"
    echo "release: committed $PROJECT_FILE; run git push to publish the source"
}

main() {
    local current latest suggested dirty
    dry_flag="" republish_flag="" build="" repo="" legacy_repo=""
    case "${1:-}" in
        "") ;;
        --dry-run)
            dry_flag=--dry-run
            [ $# -eq 1 ] || die "unexpected argument $2" 2
            ;;
        *) die "unknown argument $1 (see the usage at the top of $0)" 2 ;;
    esac
    current=$("${DIST_TOOL[@]}" marketing-version "$root/$PROJECT_FILE") || exit 1
    repo=$(sed -n 's/^KITE_RELEASES_REPO=//p' "$conf" | head -n 1)
    [ -n "$repo" ] || die "no KITE_RELEASES_REPO in $conf"
    legacy_repo=$(sed -n 's/^KITE_LEGACY_RELEASES_REPO=//p' "$conf" | head -n 1)
    TMPDIR_RELEASE=$(mktemp -d) || die "mktemp failed"
    trap 'rm -rf "$TMPDIR_RELEASE"' EXIT
    style_steps release "$(if [ -n "$dry_flag" ]; then echo 4; else echo 6; fi)"
    style_step "Version"
    echo "Current version (project.yml): $current"
    if latest=$(online_latest); then
        :
    else
        style_warn "release: could not reach $repo${legacy_repo:+ or $legacy_repo}; using the local copy"
        latest=$(latest_released)
    fi
    if [ -n "$latest" ]; then
        echo "Latest release ($repo${legacy_repo:+, $legacy_repo}): $latest"
        if ! "${DIST_TOOL[@]}" check-version "$current" "$latest" > /dev/null 2>&1; then
            style_warn "release: project.yml ($current) is behind the latest release ($latest); commit the last release's project.yml"
        fi
        suggested=$(next_patch "$(higher "$latest" "$current")")
    else
        echo "Latest release ($repo${legacy_repo:+, $legacy_repo}): none yet"
        suggested=$current
    fi
    choose_version "$current" "$suggested" "$latest"
    build=$("${BUILD_NUMBER[@]}" next "$root/$PROJECT_FILE") || exit 1
    if [ -n "$latest" ] && [ "$version" = "$latest" ]; then
        republish_flag=--republish
        confirm_republish "$version" "$build"
    fi
    style_step "Checks"
    dirty=$("$script_dir/dirty-paths.sh" "$root") || die "git status failed in $root"
    [ -z "$dirty" ] || die "the working tree has changes outside docs/design/ (scripts/dirty-paths.sh); commit them first:
$dirty"
    check_gate
    confirm_publish
    style_step "Build, sign and publish (scripts/dist.sh dist $version${dry_flag:+ $dry_flag}${republish_flag:+ $republish_flag})"
    "$dist_script" dist "$version" $dry_flag $republish_flag || die "dist failed; nothing was committed"
    if [ -n "$dry_flag" ]; then
        style_ok "release: dry run: nothing published, nothing committed"
        return 0
    fi
    style_step "Feed probe (what installed copies read)"
    probe_status=0
    probe_feed "$version" || probe_status=1
    style_step "Commit $PROJECT_FILE"
    commit_release "$version" "$repo" "${republish_flag:+, republish}"
    [ "$probe_status" -eq 0 ] || die "v$version is published, but the feed probe failed (above); check the release and its feed now"
}

# The gate binding: HEAD must be covered by a passing local gate record (a dry run only warns).
check_gate() {
    local record
    if record=$("$script_dir/gate-record.sh" "$root" HEAD 2>&1); then
        echo "Gate record:   $record"
    elif [ -n "$dry_flag" ]; then
        style_warn "release: dry run without a passing gate record (a real run stops here):
$record"
    else
        die "HEAD has no passing local gate record; nothing was built or published:
$record"
    fi
}

# PlistBuddy prints "File Doesn't Exist" on stdout (status 0) for a missing file, so the file is checked first.
plist_value() { [ -f "$1/Contents/Info.plist" ] && /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist" 2> /dev/null; }
conf_value() { sed -n "s/^$1=//p" "$conf" | head -n 1; }

# probe_feed <version>: scripts/feed-probe.sh with the built app's feed and build and the previous app's key.
probe_feed() {
    local app="$DIST_OUT/$1/$APP_NAME.app" previous="$DIST_OUT/previous/$APP_NAME.app" feed_url build key legacy_url
    local legacy=()
    feed_url=$(plist_value "$app" SUFeedURL)
    build=$(plist_value "$app" CFBundleVersion)
    key=$(plist_value "$previous" SUPublicEDKey)
    if [ -z "$key" ]; then
        style_warn "release: no previous published app in ${previous#"$root"/}: the signature is checked with the new app's own key"
        key=$(plist_value "$app" SUPublicEDKey)
    fi
    if [ -z "$feed_url" ] || [ -z "$build" ] || [ -z "$key" ]; then
        style_error "release: cannot read SUFeedURL, CFBundleVersion and SUPublicEDKey of $app"
        return 1
    fi
    legacy_url=$(conf_value KITE_LEGACY_FEED_URL)
    [ -z "$legacy_url" ] || legacy=(--legacy-feed-url "$legacy_url" --legacy-version "$(conf_value KITE_LEGACY_FEED_VERSION)")
    "$probe_script" --feed-url "$feed_url" --version "$1" --build "$build" --public-key "$key" \
        ${legacy[@]+"${legacy[@]}"}
}

confirm_publish() { # uses $version, $build, $repo, $dry_flag, $republish_flag
    local verb=Publish verbs=publishes
    [ -z "$republish_flag" ] || { verb=Republish; verbs=republishes; }
    style_step "Confirm"
    printf 'Version:       %s\nBuild number:  %s\nReleases repo: %s%s\n' "$version" "$build" "$repo" \
        "${dry_flag:+  (dry run)}"
    [ -z "$legacy_repo" ] || echo "Legacy repo:   $legacy_repo  (bridge release: also published there the old way)"
    [ -z "$republish_flag" ] || echo "Republish:     replaces the zip of release v$version and its feed item"
    ask "Confirm: y $verbs, anything else stops${dry_flag:+ (dry run: nothing is published)}" \
        "$verb $APP_NAME $version to $repo? [y/N] " || die "no answer; nothing published"
    case "$answer" in y | Y | yes | YES | Yes) ;; *) die "not confirmed; nothing published" ;; esac
}

main "$@"
