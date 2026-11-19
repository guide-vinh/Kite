#!/bin/bash
# Interactive release of Kite (`make release`): asks for the version, then runs scripts/dist.sh dist and commits the
# version and build number that dist writes into project.yml. Style of Burrow's release.sh; all the real work is dist.sh.
#
# Usage:
#   scripts/release.sh [--dry-run]
#       1. Prints the version in project.yml and the latest released version, and suggests the next one.
#          The latest released version is the highest vX.Y.Z tag of the releases repo (KITE_RELEASES_REPO in
#          dist.conf), read online and read-only with `git ls-remote --tags --refs` (15 s timeout, no prompt).
#          If that fails (offline) it prints "could not reach <repo>; using the local copy" and uses the highest
#          version in the local clone, build/dist/Kite-releases/appcast.xml. No tag and no item means nothing was
#          released yet ("none yet"), and the suggestion is project.yml's version (first release). Otherwise the
#          suggestion is the next patch of the higher of the two (0.1.2 -> 0.1.3). If the latest release is higher
#          than project.yml, it says project.yml is behind (commit the last release's project.yml).
#          This is a script on your Mac, not the app: the app's no-network rule is unchanged.
#       2. Prompts `Version [suggested]:` (Enter accepts); the version must pass dist-tool.py check-version (x.y.z,
#          not lower than project.yml's). Three bad answers end the run with status 2.
#       3. Refuses a working tree with changes outside docs/design/ (dist.sh writes project.yml at the end).
#       4. Shows version, build number and releases repo, and asks `Publish Kite <v> to <repo>? [y/N]`; only y or
#          yes goes on.
#       5. Runs `scripts/dist.sh dist <v>`, then `git add project.yml` and commits it as
#          `chore(release): Kite <v> (build <n>)`. It does not push; the source repo is yours to push.
#       --dry-run: passed to dist.sh (no network, nothing notarized or published); no commit.
#   Answers are read from stdin, so piped input works when stdin is not a terminal.
#   Output: numbered step headers ("==> release [n/total] ..."); every question is a "▶ <hint>" line (with the
#   suggested default) and the bell; green success with the release URL, yellow warnings, red errors on stderr.
#   Colors only on a terminal with NO_COLOR unset (scripts/lib/term-style.sh), plain text otherwise.
# Overrides (tests): KITE_DIST_ROOT (repo root), KITE_DIST_CONF (config file), KITE_RELEASE_DIST (the dist script),
# KITE_RELEASE_LS_REMOTE (a script run as `<script> <repo url>` instead of git ls-remote; tests never use the network).
# Exit status: 0 on success, 1 on a refusal or a failed step, 2 on bad arguments or three bad versions.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=${KITE_DIST_ROOT:-$(dirname "$script_dir")}
conf=${KITE_DIST_CONF:-$script_dir/dist.conf}
dist_script=${KITE_RELEASE_DIST:-$script_dir/dist.sh}

readonly APP_NAME=Kite
readonly PROJECT_FILE=project.yml
readonly MAX_TRIES=3
readonly APPCAST="$root/build/dist/$APP_NAME-releases/appcast.xml"
readonly DIST_TOOL=(python3 -I "$script_dir/dist-tool.py")
readonly LS_REMOTE_TIMEOUT=15
readonly BUILD_NUMBER=(python3 -I "$script_dir/build-number.py")

# shellcheck source-path=SCRIPTDIR source=lib/term-style.sh
. "$script_dir/lib/term-style.sh"

die() { style_error "release: $1"; exit "${2:-1}"; }

# The highest shortVersionString in the local appcast, or nothing.
latest_released() {
    [ -f "$APPCAST" ] || return 0
    sed -n 's/.*<sparkle:shortVersionString>\([0-9][0-9.]*\)<\/sparkle:shortVersionString>.*/\1/p' "$APPCAST" \
        | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1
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

choose_version() { # <current> <suggested>: sets $version
    local tries=0
    version=""
    while [ -z "$version" ]; do
        [ "$tries" -lt "$MAX_TRIES" ] || die "no valid version after $MAX_TRIES tries" 2
        tries=$((tries + 1))
        ask "Enter the new version (Enter = $2)" "Version [$2]: " || die "no version given" 2
        [ -n "$answer" ] || answer=$2
        if "${DIST_TOOL[@]}" check-version "$answer" "$1"; then version=$answer; fi
    done
}

commit_release() { # <version> <repo>
    local build tag="v$1"
    build=$("${BUILD_NUMBER[@]}" current "$root/$PROJECT_FILE") || exit 1
    git -C "$root" add "$PROJECT_FILE" || die "git add failed"
    git -C "$root" commit --quiet -m "chore(release): $APP_NAME $1 (build $build)" \
        || die "dist succeeded but the commit of $PROJECT_FILE failed; commit it by hand"
    style_ok "release: released $tag: https://github.com/$2/releases/tag/$tag"
    echo "release: committed $PROJECT_FILE; run git push to publish the source"
}

main() {
    local dry_flag="" current latest suggested dirty build repo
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
    TMPDIR_RELEASE=$(mktemp -d) || die "mktemp failed"
    trap 'rm -rf "$TMPDIR_RELEASE"' EXIT
    style_steps release "$(if [ -n "$dry_flag" ]; then echo 4; else echo 5; fi)"
    style_step "Version"
    echo "Current version (project.yml): $current"
    if latest=$(remote_latest "$repo"); then
        :
    else
        style_warn "release: could not reach $repo; using the local copy"
        latest=$(latest_released)
    fi
    if [ -n "$latest" ]; then
        echo "Latest release ($repo): $latest"
        if ! "${DIST_TOOL[@]}" check-version "$current" "$latest" > /dev/null 2>&1; then
            style_warn "release: project.yml ($current) is behind the latest release ($latest); commit the last release's project.yml"
        fi
        suggested=$(next_patch "$(higher "$latest" "$current")")
    else
        echo "Latest release ($repo): none yet"
        suggested=$current
    fi
    choose_version "$current" "$suggested"
    style_step "Checks"
    dirty=$("$script_dir/dirty-paths.sh" "$root") || die "git status failed in $root"
    [ -z "$dirty" ] || die "the working tree has changes outside docs/design/ (scripts/dirty-paths.sh); commit them first:
$dirty"
    build=$("${BUILD_NUMBER[@]}" next "$root/$PROJECT_FILE") || exit 1
    style_step "Confirm"
    printf 'Version:       %s\nBuild number:  %s\nReleases repo: %s%s\n' "$version" "$build" "$repo" \
        "${dry_flag:+  (dry run)}"
    ask "Confirm: y publishes, anything else stops${dry_flag:+ (dry run: nothing is published)}" \
        "Publish $APP_NAME $version to $repo? [y/N] " || die "no answer; nothing published"
    case "$answer" in y | Y | yes | YES | Yes) ;; *) die "not confirmed; nothing published" ;; esac
    style_step "Build, sign and publish (scripts/dist.sh dist $version${dry_flag:+ $dry_flag})"
    "$dist_script" dist "$version" $dry_flag || die "dist failed; nothing was committed"
    if [ -n "$dry_flag" ]; then
        style_ok "release: dry run: nothing published, nothing committed"
        return 0
    fi
    style_step "Commit $PROJECT_FILE"
    commit_release "$version" "$repo"
}

main "$@"
