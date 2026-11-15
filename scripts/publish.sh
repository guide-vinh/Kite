#!/bin/bash
# Interactive release of Kite (`make publish`): asks for the version, then runs scripts/dist.sh dist and commits the
# version and build number that dist writes into project.yml. Style of Burrow's release.sh; all the real work is dist.sh.
#
# Usage:
#   scripts/publish.sh [--dry-run]
#       1. Prints the version in project.yml and the latest released version, and suggests the next one.
#          Rule (no network): the latest released version is the highest version in the local clone of the releases
#          repo, build/dist/Kite-releases/appcast.xml, which dist.sh keeps up to date. No clone or no item in it
#          means nothing was released from this Mac yet, and the suggestion is project.yml's version (first
#          release). Otherwise the suggestion is the next patch of the higher of the two (0.1.0 -> 0.1.1).
#       2. Prompts `Version [suggested]:` (Enter accepts); the version must pass dist-tool.py check-version (x.y.z,
#          not lower than project.yml's). Three bad answers end the run with status 2.
#       3. Refuses a working tree with changes outside docs/design/ (dist.sh writes project.yml at the end).
#       4. Shows version, build number and releases repo, and asks `Publish Kite <v> to <repo>? [y/N]`; only y or
#          yes goes on.
#       5. Runs `scripts/dist.sh dist <v>`, then `git add project.yml` and commits it as
#          `chore(release): Kite <v> (build <n>)`. It does not push; the source repo is yours to push.
#       --dry-run: passed to dist.sh (no network, nothing notarized or published); no commit.
#   Answers are read from stdin, so piped input works when stdin is not a terminal.
# Overrides (tests): KITE_DIST_ROOT (repo root), KITE_DIST_CONF (config file), KITE_PUBLISH_DIST (the dist script).
# Exit status: 0 on success, 1 on a refusal or a failed step, 2 on bad arguments or three bad versions.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=${KITE_DIST_ROOT:-$(dirname "$script_dir")}
conf=${KITE_DIST_CONF:-$script_dir/dist.conf}
dist_script=${KITE_PUBLISH_DIST:-$script_dir/dist.sh}

readonly APP_NAME=Kite
readonly PROJECT_FILE=project.yml
readonly MAX_TRIES=3
readonly DESIGN_DIR=docs/design/
readonly APPCAST="$root/build/dist/$APP_NAME-releases/appcast.xml"
readonly DIST_TOOL=(python3 -I "$script_dir/dist-tool.py")
readonly BUILD_NUMBER=(python3 -I "$script_dir/build-number.py")

die() { echo "publish: $1" >&2; exit "${2:-1}"; }

# The highest shortVersionString in the local appcast, or nothing.
latest_released() {
    [ -f "$APPCAST" ] || return 0
    sed -n 's/.*<sparkle:shortVersionString>\([0-9][0-9.]*\)<\/sparkle:shortVersionString>.*/\1/p' "$APPCAST" \
        | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1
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

# Lines of `git status --porcelain` for paths outside docs/design/.
dirty_paths() {
    local line
    git -C "$root" status --porcelain | while IFS= read -r line; do
        case "${line:3}" in "$DESIGN_DIR"*) ;; *) printf '%s\n' "$line" ;; esac
    done
}

# ask <prompt>: prints the prompt, reads one line into $answer; false at end of input.
ask() {
    printf '%s' "$1"
    IFS= read -r answer || { echo; return 1; }
}

choose_version() { # <current> <suggested>: sets $version
    local tries=0
    version=""
    while [ -z "$version" ]; do
        [ "$tries" -lt "$MAX_TRIES" ] || die "no valid version after $MAX_TRIES tries" 2
        tries=$((tries + 1))
        ask "Version [$2]: " || die "no version given" 2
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
    echo "publish: released $tag: https://github.com/$2/releases/tag/$tag"
    echo "publish: committed $PROJECT_FILE; run git push to publish the source"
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
    latest=$(latest_released)
    echo "Current version (project.yml): $current"
    if [ -n "$latest" ]; then
        echo "Latest released version: $latest"
        suggested=$(next_patch "$(higher "$latest" "$current")")
    else
        echo "Latest released version: none known on this Mac"
        suggested=$current
    fi
    choose_version "$current" "$suggested"
    dirty=$(dirty_paths) || die "git status failed in $root"
    [ -z "$dirty" ] || die "the working tree has changes outside $DESIGN_DIR; commit them first:
$dirty"
    build=$("${BUILD_NUMBER[@]}" next "$root/$PROJECT_FILE") || exit 1
    repo=$(sed -n 's/^KITE_RELEASES_REPO=//p' "$conf" | head -n 1)
    [ -n "$repo" ] || die "no KITE_RELEASES_REPO in $conf"
    printf '\nVersion:       %s\nBuild number:  %s\nReleases repo: %s%s\n\n' "$version" "$build" "$repo" \
        "${dry_flag:+  (dry run)}"
    ask "Publish $APP_NAME $version to $repo? [y/N] " || die "no answer; nothing published"
    case "$answer" in y | Y | yes | YES | Yes) ;; *) die "not confirmed; nothing published" ;; esac
    "$dist_script" dist "$version" $dry_flag || die "dist failed; nothing was committed"
    if [ -n "$dry_flag" ]; then
        echo "publish: dry run: nothing published, nothing committed"
        return 0
    fi
    commit_release "$version" "$repo"
}

main "$@"
