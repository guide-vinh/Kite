#!/bin/bash
# Developer ID builds and Sparkle releases of Kite on this Mac (brief N1, in the style of Burrow's release.sh).
# Configuration: scripts/dist.conf (notary profile, releases repo). The team id is not committed: it comes from the
# environment variable KITE_TEAM_ID if set, else from the git-ignored scripts/dist.local.conf (KITE_TEAM_ID=<id>);
# dist.conf's placeholder YOURTEAMID is refused. No certificate name, Apple ID or password is ever stored or printed.
#
# Usage:
#   scripts/dist.sh verify-sign
#       Release build of project.yml's version and build number (nothing bumped), copied to build/verify-sign/,
#       Developer ID signed with --timestamp=none (no request to Apple), then checked. No notarization.
#   scripts/dist.sh dist <x.y.z> [--dry-run]
#       Release build with MARKETING_VERSION=<x.y.z> (not lower than project.yml's; equal is fine for the first
#       release; a version already released or in the feed is refused) and the next build number (same zero-warning and recorder gates
#       as `make release-build`), copy, Developer ID sign (secure timestamp), check, zip, notarize (keychain profile),
#       staple, validate, spctl, re-zip, zip check (no AppleDouble entries; a plain `unzip` gives an app that passes
#       codesign --verify --deep --strict, stapler validate and spctl), disk image (Kite-<x.y.z>.dmg: app and an
#       Applications link, UDZO, Developer ID signed, notarized, stapled, spctl), Sparkle sign_update (of the zip, the
#       update asset), appcast item, sign_update of the feed (embedded signature, checked against the project's public
#       key), release checks (scripts/release-checks.sh package: the quarantined zip and disk
#       image pass syspolicy_check distribution and spctl, every Mach-O needs at most macOS 14, CFBundleVersion ==
#       sparkle:version, the Team ID and SUPublicEDKey equal the previous release's app; then scripts/smoke-launch.sh:
#       the app of the final zip runs ~15 s with a throwaway home, shows a window, no crash report or dyld error), then
#       publish to the releases repo
#       (KITE_RELEASES_REPO, the Kite repo itself; ADR 2026-12-02): the feed is an asset of every release, so before
#       the build the appcast.xml of the latest release is downloaded (build/dist/feed/; `gh release view` and
#       `gh release download`), the new item is added to it. Then the new version and build number are written into
#       project.yml and committed (`chore(release): Kite <x.y.z> (build <n>)`, project.yml only) on KITE_RELEASES_BRANCH,
#       which must be checked out; that commit is tagged v<x.y.z> (annotated) and only the tag is pushed to the git
#       remote KITE_RELEASES_REMOTE (default origin; it must name the releases repo), so the release's tag is the
#       commit that carries the released version. Your branch is not pushed: push it yourself. Then ONE
#       `gh release create v<x.y.z> <zip> <dmg> appcast.xml --verify-tag --latest` publishes the zip (Sparkle
#       updates), the disk image (first downloads) and the full feed together. The zip is named
#       Kite-<x.y.z>-macOS.zip, never Kite-<x.y.z>.zip: that is the name of GitHub's own "Source code" archive. The app reads https://github.com/<repo>/releases/latest/download/appcast.xml (project.yml's Release
#       KITE_SPARKLE_FEED_URL; the built Info.plist must name exactly that URL, or the run stops).
#       While KITE_LEGACY_RELEASES_REPO is set (the bridge release only), the release is ALSO published the old way to
#       that repo, so installed copies that still read its raw appcast.xml find it: clean clone in
#       build/dist/Kite-releases, first run only main is created with an empty appcast.xml, `gh release create` with
#       the zip (only) there, then its own appcast (enclosure URL in that repo) is committed and pushed to its main.
#       When the releases repo has no release yet, the new feed starts from the legacy feed (full history).
#       A real run refuses a configured legacy repo that is archived (`gh repo view --json isArchived`): Kite-releases
#       is archived at 0.1.7, so its lines are gone from dist.conf (brief RELCHECK item 1).
#       The previous release's app: a real run downloads the zip asset of the latest release of the releases repo into
#       build/dist/previous/ and extracts it (the reference of the release checks and of release.sh's feed probe);
#       a dry run uses what the last real run left there, if anything.
#       Output in
#       build/dist/<x.y.z>/ (appcast.xml, and legacy-appcast.xml while the legacy repo is set).
#       --dry-run: no network at all (no clone, fetch, push, gh, timestamp), no notarization (the zip check runs
#       without the staple and spctl checks; the disk image is signed without a timestamp; the release checks skip
#       syspolicy_check and spctl, the smoke launch runs), no sign_update; the
#       appcast item is marked as not signed, the would-be appcasts are written next to the zip (from the local
#       build/dist/feed/appcast.xml, else the legacy checkout's feed, else empty), the publish commands are printed
#       (project.yml write, commit, tag, tag push, gh), project.yml is left unchanged and nothing is committed.
#   scripts/dist.sh dist <x.y.z> --republish [--dry-run]
#       Republishes the latest released version with the next build number (release.sh asks first): the same build,
#       signature, notarization, zip and sign_update as above, but the release v<x.y.z> must exist already and the
#       feed must hold its item as its latest version, with a build lower than the new one (checked on the fetched
#       feed before building). Then `gh release upload v<x.y.z> <zip> <dmg> appcast.xml --clobber` replaces the zip,
#       the disk image and the feed of the existing release (no new release, no tag change; the feed item of that version is replaced: new
#       sparkle:version, length, edSignature, pubDate; the other items kept), and the release notes are updated to
#       the new build. With the legacy repo set, the same is done there the old way (upload --clobber, feed pushed to
#       its main). project.yml gets the new build number (not committed here; release.sh commits it). A dry run needs the local feed (build/dist/feed or the
#       legacy checkout) and prints the item it would replace.
#   scripts/dist.sh notarize [--dry-run]
#       Notarized local build without publishing: Release build of project.yml's current version with the next build
#       number (same gates as `dist`), copy, Developer ID sign (secure timestamp), check, zip, notarize (keychain
#       profile), staple, validate, spctl, re-zip, zip check, disk image (signed, notarized, stapled). No Sparkle
#       sign_update, no appcast, no gh, no git clone or push; project.yml is left unchanged. Output in
#       build/notarize/<version>/ (Kite.app, Kite-<version>-macOS.zip, Kite-<version>.dmg).
#       --dry-run: everything up to notarization (signed with --timestamp=none; zip check without staple and spctl;
#       image signed without a timestamp), then the notarize and staple commands are printed instead of run.
# Overrides (tests): KITE_DIST_ROOT (repo root), KITE_DIST_CONF (config file), KITE_DIST_LOCAL_CONF (the local team id
# file), SPARKLE_BIN (folder of sign_update,
# default the SwiftPM artifact under build/SourcePackages), KITE_LEGACY_RELEASES_REMOTE (clone URL of the legacy repo),
# KITE_RELEASES_REMOTE (the git remote of the source repo the release tag is pushed to, default origin),
# KITE_DIST_RELEASE_CHECKS and KITE_DIST_SMOKE_LAUNCH (the package check and smoke launch scripts).
# Output: numbered step headers ("==> dist [n/total] ..."), green success, yellow warnings, red errors on stderr;
# colors only on a terminal with NO_COLOR unset (scripts/lib/term-style.sh), plain text otherwise.
# Exit status: 0 on success, 1 on a failed step, 2 on bad arguments.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=${KITE_DIST_ROOT:-$(dirname "$script_dir")}
conf=${KITE_DIST_CONF:-$script_dir/dist.conf}
local_conf=${KITE_DIST_LOCAL_CONF:-$script_dir/dist.local.conf}

readonly APP_NAME=Kite
readonly PROJECT_FILE=project.yml
readonly BUILD_DIR="$root/build"
readonly DIST_DIR="$BUILD_DIR/dist"
readonly DERIVED_DATA="$BUILD_DIR/DerivedData-dist"
readonly BUILT_APP="$DERIVED_DATA/Build/Products/Release/$APP_NAME.app"
readonly NOTARIZE_DIR="$BUILD_DIR/notarize"
readonly VERIFY_DIR="$BUILD_DIR/verify-sign"
readonly CHECKOUT="$DIST_DIR/$APP_NAME-releases"
readonly PREVIOUS_DIR="$DIST_DIR/previous"
readonly RELEASE_CHECKS=${KITE_DIST_RELEASE_CHECKS:-$script_dir/release-checks.sh}
readonly SMOKE_LAUNCH=${KITE_DIST_SMOKE_LAUNCH:-$script_dir/smoke-launch.sh}
readonly FEED_DIR="$DIST_DIR/feed"
readonly FEED_NAME=appcast.xml
readonly SPARKLE_BIN="${SPARKLE_BIN:-$BUILD_DIR/SourcePackages/artifacts/sparkle/Sparkle/bin}"
readonly DEVELOPER_ID="$script_dir/developer-id.sh"
readonly DIST_TOOL=(python3 -I "$script_dir/dist-tool.py")
readonly ED25519_VERIFY=(python3 -I "$script_dir/ed25519-verify.py")
readonly BUILD_NUMBER=(python3 -I "$script_dir/build-number.py")
readonly TEAM_ID_PLACEHOLDER=YOURTEAMID
readonly REPO_PATTERN='^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$'
readonly RELEASES_REMOTE=${KITE_RELEASES_REMOTE:-origin}

# shellcheck source-path=SCRIPTDIR source=lib/term-style.sh
. "$script_dir/lib/term-style.sh"

made_files=()
dry_run=0
republish=0
published_build=""
latest_release=""

die() { style_error "dist: $1"; exit "${2:-1}"; }
usage() { die "$1 (see the usage at the top of $0)" 2; }
step() { style_step "$@"; }
made() { made_files+=("$1"); }

# Reads the known keys of the config file (KEY=value lines; nothing is executed).
load_conf() {
    local key value
    team_id="" notary_profile="" releases_repo="" releases_branch="" sparkle_account=""
    legacy_repo="" legacy_branch=""
    [ -f "$conf" ] || die "no config file at $conf"
    while IFS='=' read -r key value; do
        case "$key" in
            KITE_TEAM_ID) team_id=$value ;;
            KITE_NOTARY_PROFILE) notary_profile=$value ;;
            KITE_RELEASES_REPO) releases_repo=$value ;;
            KITE_RELEASES_BRANCH) releases_branch=$value ;;
            KITE_LEGACY_RELEASES_REPO) legacy_repo=$value ;;
            KITE_LEGACY_RELEASES_BRANCH) legacy_branch=$value ;;
            KITE_SPARKLE_ACCOUNT) sparkle_account=$value ;;
        esac
    done < <(grep -E '^[A-Z_]+=' "$conf")
    resolve_team_id
    [[ "$releases_repo" =~ $REPO_PATTERN ]] || die "KITE_RELEASES_REPO in $conf must be owner/name"
    [ -n "$releases_branch" ] || die "KITE_RELEASES_BRANCH is empty in $conf"
    [ -n "$sparkle_account" ] || die "KITE_SPARKLE_ACCOUNT is empty in $conf"
    feed_url="https://github.com/$releases_repo/releases/latest/download/$FEED_NAME"
    [ -n "$legacy_repo" ] || return 0
    [[ "$legacy_repo" =~ $REPO_PATTERN ]] || die "KITE_LEGACY_RELEASES_REPO in $conf must be owner/name"
    [ "$legacy_repo" != "$releases_repo" ] || die "KITE_LEGACY_RELEASES_REPO in $conf must differ from KITE_RELEASES_REPO"
    [ -n "$legacy_branch" ] || die "KITE_LEGACY_RELEASES_BRANCH is empty in $conf (KITE_LEGACY_RELEASES_REPO is set)"
    legacy_remote=${KITE_LEGACY_RELEASES_REMOTE:-https://github.com/$legacy_repo.git}
    legacy_feed_url="https://raw.githubusercontent.com/$legacy_repo/$legacy_branch/$FEED_NAME"
}

# The team id: the environment's KITE_TEAM_ID, else the local file's, else dist.conf's (only the placeholder there).
resolve_team_id() {
    local key value
    if [ -n "${KITE_TEAM_ID:-}" ]; then
        team_id=$KITE_TEAM_ID
    elif [ -f "$local_conf" ]; then
        while IFS='=' read -r key value; do
            [ "$key" = KITE_TEAM_ID ] && team_id=$value
        done < <(grep -E '^KITE_TEAM_ID=' "$local_conf")
    fi
    if [ -z "$team_id" ] || [ "$team_id" = "$TEAM_ID_PLACEHOLDER" ]; then
        die "no Developer ID team id: export KITE_TEAM_ID=<id>, or put the line KITE_TEAM_ID=<id> in $local_conf (git-ignored); $conf holds only the placeholder $TEAM_ID_PLACEHOLDER"
    fi
}

# The built app must read the feed this run publishes (project.yml's Release KITE_SPARKLE_FEED_URL vs dist.conf).
check_feed_url() {
    local built
    built=$(/usr/libexec/PlistBuddy -c 'Print :SUFeedURL' "$BUILT_APP/Contents/Info.plist" 2> /dev/null) || built=""
    [ "$built" = "$feed_url" ] \
        || die "the built Info.plist has SUFeedURL '$built', not $feed_url (KITE_SPARKLE_FEED_URL in $PROJECT_FILE vs KITE_RELEASES_REPO in $conf)"
}

project_value() { # <key>: the value the app target's Release build uses (configs: Release:, else base)
    "$script_dir/project-setting.sh" "$root/$PROJECT_FILE" "$APP_NAME" "$1"
}

# build_release <version> <build number> <log>: the Release build with the gates of `make release-build`.
build_release() {
    step "Release build $1 (build $2)"
    "$script_dir/run-logged.sh" "$3" -- \
        xcodebuild -project "$root/$APP_NAME.xcodeproj" -scheme "$APP_NAME" -configuration Release \
        -destination 'platform=macOS' -derivedDataPath "$DERIVED_DATA" \
        -clonedSourcePackagesDirPath "$BUILD_DIR/SourcePackages" \
        -disableAutomaticPackageResolution -skipPackagePluginValidation \
        build MARKETING_VERSION="$1" CURRENT_PROJECT_VERSION="$2" || die "the Release build failed (log: $3)"
    made "$3"
    made "$DERIVED_DATA"
    "$script_dir/check-warnings.sh" "$3" "$script_dir/allowed-warnings.txt" || die "the Release build has warnings"
    "$script_dir/check-recorder-symbols.sh" "$BUILT_APP" absent || die "the recorder gate failed"
    "$script_dir/check-livecheck-hooks.sh" "$BUILT_APP" absent || die "the live-check hook gate failed"
    check_feed_url
    style_ok "dist: Release build $1 (build $2) passed the warning, recorder and live-check hook gates"
}

# copy_and_sign <folder> <version> <build number> [--no-timestamp]: copy (verified by finish-release.sh), then the
# Developer ID signature and its check.
copy_and_sign() {
    local app_id
    app_id=$(project_value PRODUCT_BUNDLE_IDENTIFIER)
    [ -n "$app_id" ] || die "no PRODUCT_BUNDLE_IDENTIFIER in $PROJECT_FILE"
    "$script_dir/finish-release.sh" "$BUILT_APP" "$1" "$app_id" "$2" "$3" || die "the copy of the build failed"
    app="$1/$APP_NAME.app"
    made "$app"
    step "Developer ID signature${4:+ (no timestamp)}"
    "$DEVELOPER_ID" sign "$app" --team-id "$team_id" ${4:+"$4"} || die "signing failed"
    "$DEVELOPER_ID" check "$app" --developer-id || die "the signature check failed"
}

cmd_verify_sign() {
    [ $# -eq 0 ] || usage "verify-sign takes no arguments"
    load_conf
    local version build
    version=$(project_value MARKETING_VERSION)
    build=$("${BUILD_NUMBER[@]}" current "$root/$PROJECT_FILE") || exit 1
    [ -n "$version" ] || die "no MARKETING_VERSION in $PROJECT_FILE"
    style_steps dist 2
    build_release "$version" "$build" "$BUILD_DIR/logs/verify-sign.log"
    copy_and_sign "$VERIFY_DIR" "$version" "$build" --no-timestamp
    list_files
    style_ok "dist: verify-sign passed (not notarized; spctl rejects it until then)"
}

list_files() {
    local file
    echo "dist: files made by this run:"
    for file in ${made_files[@]+"${made_files[@]}"}; do echo "  ${file#"$root"/}"; done
}

# act <command...>: runs the command (real run) or appends it, shell-quoted, to the publish plan (dry run), so the
# plan shows exactly what a real run executes.
act() {
    if [ "$dry_run" -eq 1 ]; then
        printf '  %s\n' "$(printf '%q ' "$@")" >> "$plan"
        return 0
    fi
    "$@"
}
plan_note() { [ "$dry_run" -eq 0 ] || printf '  # %s\n' "$1" >> "$plan"; }

# Switches the clean legacy checkout to its branch: origin's branch if it exists (remote_has_branch=1), else an
# unborn branch (remote_has_branch=0, first run).
use_legacy_branch() {
    local status branch=$legacy_branch
    git -C "$CHECKOUT" ls-remote --exit-code --heads origin "$branch" > /dev/null
    status=$?
    if [ "$status" -eq 2 ]; then
        remote_has_branch=0
        git -C "$CHECKOUT" rev-parse --verify --quiet HEAD > /dev/null \
            && die "$CHECKOUT has commits but origin has no branch $branch; remove the checkout and run again"
        git -C "$CHECKOUT" symbolic-ref HEAD "refs/heads/$branch" || die "cannot start branch $branch"
        return 0
    fi
    [ "$status" -eq 0 ] || die "git ls-remote failed for $legacy_remote"
    remote_has_branch=1
    if git -C "$CHECKOUT" rev-parse --verify --quiet "refs/heads/$branch" > /dev/null; then
        { git -C "$CHECKOUT" checkout --quiet "$branch" \
            && git -C "$CHECKOUT" merge --quiet --ff-only "origin/$branch"; } \
            || die "cannot fast-forward $branch of $CHECKOUT to origin/$branch"
    else
        git -C "$CHECKOUT" checkout --quiet -b "$branch" --track "origin/$branch" || die "cannot check out $branch"
    fi
    [ -z "$(git -C "$CHECKOUT" rev-list "origin/$branch..$branch")" ] \
        || die "$branch of $CHECKOUT has commits that are not on origin; push or remove them first"
}

# The checkout's origin is the legacy releases repo: its configured URL or the one url.insteadOf rules turn it into
# (`remote get-url`, e.g. https rewritten to git@github.com:) names the same repository (dist-tool.py same-repo).
checkout_is_legacy_clone() {
    local configured actual
    configured=$(git -C "$CHECKOUT" config --get remote.origin.url) || return 1
    actual=$(git -C "$CHECKOUT" remote get-url origin) || return 1
    "${DIST_TOOL[@]}" same-repo "$legacy_remote" "$configured" "$actual"
}

# Real run with the legacy repo set: a clean clone of it in build/dist/, up to date with origin.
prepare_checkout() {
    step "Legacy releases checkout of $legacy_repo"
    if [ -d "$CHECKOUT/.git" ]; then
        checkout_is_legacy_clone || die "$CHECKOUT is not a clone of $legacy_remote"
        git -C "$CHECKOUT" fetch --quiet origin || die "git fetch failed in $CHECKOUT"
    else
        { mkdir -p "$DIST_DIR" && git clone --quiet "$legacy_remote" "$CHECKOUT"; } || die "git clone failed"
        made "$CHECKOUT"
    fi
    [ -z "$(git -C "$CHECKOUT" status --porcelain)" ] || die "$CHECKOUT has local changes"
    use_legacy_branch
}

# Version and build number; a real run also needs a clean tree (docs/design/ may be dirty), the tools, no release of
# that version yet (or, for a republish, that release), and the current feed(s).
preflight() {
    local current tree
    [[ "$version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] || usage "the version must be x.y.z"
    current=$("${DIST_TOOL[@]}" marketing-version "$root/$PROJECT_FILE") || exit 1
    "${DIST_TOOL[@]}" check-version "$version" "$current" || exit 1
    build=$("${BUILD_NUMBER[@]}" next "$root/$PROJECT_FILE") || exit 1
    if [ -z "$(project_value KITE_SPARKLE_PUBLIC_KEY)" ]; then
        # A release without the key could never update itself.
        [ "$dry_run" -eq 1 ] || die "KITE_SPARKLE_PUBLIC_KEY is empty in $PROJECT_FILE: paste the public key first"
        style_warn "dist: KITE_SPARKLE_PUBLIC_KEY is empty: this build has no updater (a real run refuses)"
    fi
    if [ "$dry_run" -eq 1 ]; then
        [ "$republish" -eq 0 ] || check_republish
        return 0
    fi
    [ -n "$notary_profile" ] || die "KITE_NOTARY_PROFILE is empty in $conf"
    tree=$("$script_dir/dirty-paths.sh" "$root") || die "git status failed in $root"
    [ -z "$tree" ] || die "the working tree is not clean; commit first (a real run commits $PROJECT_FILE)"
    [ -x "$SPARKLE_BIN/sign_update" ] || die "no sign_update in $SPARKLE_BIN (build once, or set SPARKLE_BIN)"
    if [ -n "$legacy_repo" ]; then
        check_not_archived "$legacy_repo"
        prepare_checkout
        release_state "$legacy_repo"
        [ "$republish" -eq 0 ] || [ "$remote_has_branch" -eq 1 ] \
            || die "origin of $CHECKOUT has no branch $legacy_branch, so no feed item to replace"
    fi
    release_state "$releases_repo"
    [ "$republish" -eq 1 ] || check_source_repo
    fetch_feed
    fetch_previous_app
    [ "$republish" -eq 0 ] || check_republish
}

# check_not_archived <repo>: an archived repo takes no release and no push; a configured legacy repo must be live.
check_not_archived() {
    local archived
    archived=$(gh repo view "$1" --json isArchived --jq .isArchived 2>&1) || die "gh repo view failed for $1: $archived"
    [ "$archived" = false ] \
        || die "the legacy repo $1 is archived (isArchived: $archived); remove KITE_LEGACY_RELEASES_REPO and KITE_LEGACY_RELEASES_BRANCH from $conf"
}

# Real run: the app of the latest release (its zip asset) into build/dist/previous/, the reference of the release
# checks (Team ID, SUPublicEDKey) and of release.sh's feed probe. No release yet: nothing (the checks say so).
fetch_previous_app() {
    local zips zip
    { rm -rf "$PREVIOUS_DIR" && mkdir -p "$PREVIOUS_DIR/download"; } || die "cannot create $PREVIOUS_DIR"
    if [ -z "$latest_release" ]; then
        style_warn "dist: $releases_repo has no release yet: no previous app to compare the Team ID and SUPublicEDKey with"
        return 0
    fi
    gh release download "$latest_release" --repo "$releases_repo" --pattern '*.zip' --dir "$PREVIOUS_DIR/download" \
        --clobber || die "cannot download the zip of the latest release $latest_release of $releases_repo"
    zips=("$PREVIOUS_DIR/download"/*-macOS.zip)
    [ -f "${zips[0]}" ] || zips=("$PREVIOUS_DIR/download"/*.zip)
    zip=${zips[0]}
    [ ${#zips[@]} -eq 1 ] && [ -f "$zip" ] || die "the latest release $latest_release of $releases_repo has no single app zip"
    ditto -x -k "$zip" "$PREVIOUS_DIR" || die "cannot extract $zip"
    [ -d "$PREVIOUS_DIR/$APP_NAME.app/Contents/MacOS" ] || die "$zip holds no $APP_NAME.app at its top"
    made "$PREVIOUS_DIR"
    echo "dist: the previous release's app ($latest_release) is in ${PREVIOUS_DIR#"$root"/}"
}

# A new release commits project.yml on KITE_RELEASES_BRANCH and pushes its tag through RELEASES_REMOTE, which must
# name the releases repo (dist-tool.py same-repo: configured URL or the url.insteadOf rewrite); no local tag v<x.y.z>.
check_source_repo() {
    local branch configured actual
    branch=$(git -C "$root" symbolic-ref --quiet --short HEAD) || die "HEAD is detached; check out $releases_branch first"
    [ "$branch" = "$releases_branch" ] || die "$root is on $branch; a release is committed on $releases_branch (KITE_RELEASES_BRANCH)"
    configured=$(git -C "$root" config --get "remote.$RELEASES_REMOTE.url") || die "$root has no git remote $RELEASES_REMOTE"
    actual=$(git -C "$root" remote get-url "$RELEASES_REMOTE") || die "git remote get-url $RELEASES_REMOTE failed"
    "${DIST_TOOL[@]}" same-repo "https://github.com/$releases_repo.git" "$configured" "$actual" \
        || die "git remote $RELEASES_REMOTE of $root is not $releases_repo (KITE_RELEASES_REPO in $conf)"
    ! git -C "$root" rev-parse --verify --quiet "refs/tags/v$version" > /dev/null \
        || die "tag v$version exists already in $root"
}

# release_state <repo>: a new release needs no release v<version> in <repo>; a republish needs it.
release_state() {
    local view
    if view=$(gh release view "v$version" --repo "$1" 2>&1); then
        [ "$republish" -eq 1 ] || die "release v$version exists already in $1"
        return 0
    fi
    case "$view" in *"release not found"*) ;; *) die "gh release view failed: $view" ;; esac
    [ "$republish" -eq 0 ] || die "there is no release v$version in $1 to republish"
}

# Real run: the feed of the releases repo is the appcast.xml asset of its latest release, downloaded to
# build/dist/feed/. No release yet (first release in that repo): no file, so the feed starts from the legacy feed.
fetch_feed() {
    local latest
    step "Feed of $releases_repo (appcast.xml of its latest release)"
    { rm -rf "$FEED_DIR" && mkdir -p "$FEED_DIR"; } || die "cannot create $FEED_DIR"
    if latest=$(gh release view --repo "$releases_repo" --json tagName --jq .tagName 2>&1); then
        latest_release=$latest
        gh release download "$latest" --repo "$releases_repo" --pattern "$FEED_NAME" --dir "$FEED_DIR" --clobber \
            || die "cannot download $FEED_NAME of the latest release $latest of $releases_repo; a release without the feed would drop every older item"
        made "$FEED_DIR/$FEED_NAME"
        return 0
    fi
    case "$latest" in *"release not found"*) ;; *) die "gh release view failed: $latest" ;; esac
    if [ -n "$legacy_repo" ]; then
        style_warn "dist: $releases_repo has no release yet: the feed starts from the legacy feed of $legacy_repo"
    else
        style_warn "dist: $releases_repo has no release yet and no legacy repo is set: the feed starts empty"
    fi
}

# The feed the new item is added to: the releases repo's (downloaded, or left by the last real run), else the legacy
# checkout's while the legacy repo is set; nothing means a new, empty feed.
main_base_feed() {
    if [ -f "$FEED_DIR/$FEED_NAME" ]; then
        echo "$FEED_DIR/$FEED_NAME"
    elif [ -n "$legacy_repo" ] && [ -f "$CHECKOUT/$FEED_NAME" ]; then
        echo "$CHECKOUT/$FEED_NAME"
    fi
}

# A republish replaces the feed item of the latest version: each feed it changes (fetched, or the local copy in a dry
# run) must hold it, and the new build must be greater than every build in it. Sets published_build.
check_republish() {
    local feed
    feed=$(main_base_feed)
    [ -n "$feed" ] || die "no local feed ($FEED_DIR/$FEED_NAME): a republish replaces an item of the releases feed"
    published_build=$("${DIST_TOOL[@]}" republish-check "$feed" "$version" "$build") \
        || die "cannot republish $version as build $build (feed: $feed)"
    if [ -n "$legacy_repo" ]; then
        [ -f "$CHECKOUT/$FEED_NAME" ] || die "no legacy feed at $CHECKOUT/$FEED_NAME to republish into"
        "${DIST_TOOL[@]}" republish-check "$CHECKOUT/$FEED_NAME" "$version" "$build" > /dev/null \
            || die "cannot republish $version as build $build (legacy feed: $CHECKOUT/$FEED_NAME)"
    fi
    style_warn "dist: republish: replaces the zip of release v$version and its feed item (build $published_build) with build $build"
}

sparkle_signature() {
    local output signature
    output=$("$SPARKLE_BIN/sign_update" --account "$sparkle_account" "$zip") || die "sign_update failed for $zip"
    signature=$(printf '%s\n' "$output" | sed -n 's/.*sparkle:edSignature="\([^"]*\)".*/\1/p' | head -n 1)
    [ -n "$signature" ] || die "sign_update printed no sparkle:edSignature"
    echo "$signature"
}

# Real run: sign_update embeds the feed's EdDSA signature (Sparkle signed feeds; ADR 2026-12-03
# sparkle-signed-feed-and-verified-archives), then the signature is checked against project.yml's
# KITE_SPARKLE_PUBLIC_KEY before anything is published, so a feed signed with another key never ships.
sign_feed() { # <feed>
    local signature part="$1.signed-part"
    "$SPARKLE_BIN/sign_update" --account "$sparkle_account" "$1" > /dev/null || die "sign_update failed for $1"
    signature=$("${DIST_TOOL[@]}" feed-signature "$1" "$part") || die "sign_update left no valid signature in $1"
    "${ED25519_VERIFY[@]}" "$(project_value KITE_SPARKLE_PUBLIC_KEY)" "$signature" "$part" > /dev/null \
        || die "the feed signature of $1 does not verify with KITE_SPARKLE_PUBLIC_KEY"
    rm -f "$part"
    echo "dist: $1 is signed (sparkle-signatures, verified with KITE_SPARKLE_PUBLIC_KEY)"
}

# add_item <base feed or empty> <out feed> <item out> <feed link> <zip URL>: the appcast with this release's item.
add_item() {
    local feed_args=() replace_args=()
    [ -n "$1" ] && feed_args=(--feed "$1")
    [ "$republish" -eq 1 ] && replace_args=(--replace)
    "${DIST_TOOL[@]}" appcast-add ${feed_args[@]+"${feed_args[@]}"} ${replace_args[@]+"${replace_args[@]}"} \
        --out "$2" --item-out "$3" --title "$APP_NAME" --link "$4" --version "$version" --build "$build" \
        --url "$5" --length "$length" --min-system "$min_system" "${signature_args[@]}" \
        || die "the appcast item was refused ($2)"
    made "$3"
    made "$2"
}

# Asset names. The zip is not <app>-<version>.zip: GitHub names its "Source code" archive of tag v<version> that way.
zip_name() { echo "$APP_NAME-$version-macOS.zip"; }
dmg_name() { echo "$APP_NAME-$version.dmg"; }
zip_url() { echo "https://github.com/$1/releases/download/v$version/$(zip_name)"; }

write_appcast() {
    local legacy_base=""
    signature_args=(--unsigned)
    min_system=$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$app/Contents/Info.plist") \
        || die "no LSMinimumSystemVersion in $app"
    length=$(stat -f %z "$zip") || die "cannot read the size of $zip"
    if [ "$dry_run" -eq 0 ]; then
        step "Sparkle sign_update"
        signature=$(sparkle_signature) || exit 1
        signature_args=(--signature "$signature")
    fi
    step "Appcast item $version (build $build${published_build:+, replaces the item of build $published_build})"
    add_item "$(main_base_feed)" "$out/$FEED_NAME" "$out/appcast-item.xml" "$feed_url" "$(zip_url "$releases_repo")"
    [ "$dry_run" -eq 1 ] || sign_feed "$out/$FEED_NAME"
    cat "$out/appcast-item.xml"
    [ -n "$legacy_repo" ] || return 0
    [ -f "$CHECKOUT/$FEED_NAME" ] && legacy_base="$CHECKOUT/$FEED_NAME"
    add_item "$legacy_base" "$out/legacy-$FEED_NAME" "$out/legacy-appcast-item.xml" "$legacy_feed_url" \
        "$(zip_url "$legacy_repo")"
    [ "$dry_run" -eq 1 ] || sign_feed "$out/legacy-$FEED_NAME"
    echo "dist: legacy feed item ($legacy_repo, bridge release): enclosure $(zip_url "$legacy_repo")"
}

# First run only: branch main of the legacy repo starts with an empty feed, so `gh release create` can target it and
# the feed never lists a zip that is not uploaded yet.
start_feed() {
    act "${DIST_TOOL[@]}" appcast-new --out "$CHECKOUT/$FEED_NAME" --title "$APP_NAME" --link "$legacy_feed_url" \
        || die "cannot write the empty feed"
    act git -C "$CHECKOUT" add "$FEED_NAME" || die "git add failed"
    act git -C "$CHECKOUT" commit --quiet -m "Start the $APP_NAME update feed" || die "git commit failed"
    act git -C "$CHECKOUT" push --quiet -u origin "$legacy_branch" || die "cannot push branch $legacy_branch"
}

# The legacy feed of the bridge release: copied into the checkout, committed and pushed to its branch.
push_legacy_feed() { # <commit message> <what failed before, for the error>
    act cp "$out/legacy-$FEED_NAME" "$CHECKOUT/$FEED_NAME" || die "cannot copy the legacy appcast"
    act git -C "$CHECKOUT" add "$FEED_NAME" || die "git add failed"
    act git -C "$CHECKOUT" commit --quiet -m "$1" || die "git commit failed"
    act git -C "$CHECKOUT" push --quiet origin "$legacy_branch" \
        || die "$2, but the legacy feed is not pushed: git -C $CHECKOUT push origin $legacy_branch"
}

# Republish: the zip and the feed of the existing release are replaced together (same tag, same asset names).
publish_republish() {
    local tag="v$version"
    step "Republish $tag to $releases_repo (build $build replaces build $published_build)"
    plan_note "republish of $tag: replaces its zip, its disk image and its $FEED_NAME (item of build $published_build); no new release or tag"
    act gh release upload "$tag" "$zip" "$dmg" "$out/$FEED_NAME" --repo "$releases_repo" --clobber \
        || die "gh release upload failed; check the assets of $tag in $releases_repo"
    act gh release edit "$tag" --repo "$releases_repo" --notes "$APP_NAME $version (build $build)" \
        || style_warn "dist: the release notes of $tag still name the old build (gh release edit failed); the zip and feed are published"
    [ -n "$legacy_repo" ] || return 0
    step "Republish $tag to the legacy repo $legacy_repo (bridge)"
    [ "$dry_run" -eq 0 ] || act git -C "$CHECKOUT" fetch --quiet origin
    act gh release upload "$tag" "$zip" --repo "$legacy_repo" --clobber \
        || die "$tag is republished in $releases_repo, but gh release upload failed in $legacy_repo"
    push_legacy_feed "$APP_NAME $version (build $build, republish)" "the zip of $tag in $legacy_repo is replaced"
    act gh release edit "$tag" --repo "$legacy_repo" --notes "$APP_NAME $version (build $build)" \
        || style_warn "dist: the release notes of $tag in $legacy_repo still name the old build"
}

# The bridge release, the old way: zip as a release of the legacy repo, its own feed pushed to its branch.
publish_legacy() {
    local tag="v$version"
    step "Publish $tag to the legacy repo $legacy_repo (bridge: installed copies still read its feed)"
    if [ "$dry_run" -eq 1 ]; then
        [ -d "$CHECKOUT/.git" ] && act git -C "$CHECKOUT" fetch --quiet origin
        [ -d "$CHECKOUT/.git" ] || act git clone --quiet "$legacy_remote" "$CHECKOUT"
        plan_note "first run only (origin has no branch $legacy_branch yet):"
        start_feed
        plan_note "every run:"
    elif [ "$remote_has_branch" -eq 0 ]; then
        start_feed
    fi
    act gh release create "$tag" "$zip" --repo "$legacy_repo" --target "$legacy_branch" \
        --title "$APP_NAME $version" --notes "$APP_NAME $version (build $build)" \
        || die "$tag is published in $releases_repo, but gh release create failed in $legacy_repo"
    push_legacy_feed "$APP_NAME $version (build $build)" "release $tag exists in $legacy_repo"
}

publish() {
    local tag="v$version"
    if [ "$republish" -eq 1 ]; then
        publish_republish
        act "${BUILD_NUMBER[@]}" write "$root/$PROJECT_FILE" "$build" || die "cannot write the build number"
        return
    fi
    commit_and_tag
    step "Publish $tag to $releases_repo (zip, disk image and $FEED_NAME as its assets)"
    plan_note "read first by a real run: the $FEED_NAME of the latest release of $releases_repo (gh release view, gh release download)"
    act gh release create "$tag" "$zip" "$dmg" "$out/$FEED_NAME" --repo "$releases_repo" --verify-tag \
        --title "$APP_NAME $version" --notes "$APP_NAME $version (build $build)" --latest \
        || die "tag $tag is pushed to $releases_repo, but gh release create failed; nothing else was published. Run it again by hand: gh release create $tag $zip $dmg $out/$FEED_NAME --repo $releases_repo --verify-tag --latest"
    [ -z "$legacy_repo" ] || publish_legacy
}

# The release's tag names the commit that carries the released version: project.yml is written and committed on the
# releases branch, tagged, and only the tag is pushed (the branch is the user's to push).
commit_and_tag() {
    local tag="v$version" undo="undo: git -C $root tag -d v$version; git -C $root reset --soft HEAD~1; git -C $root restore --staged --worktree $PROJECT_FILE"
    step "Commit $PROJECT_FILE and tag $tag"
    act "${BUILD_NUMBER[@]}" write "$root/$PROJECT_FILE" "$build" || die "cannot write the build number"
    act "${DIST_TOOL[@]}" write-marketing-version "$root/$PROJECT_FILE" "$version" || die "cannot write the version"
    act git -C "$root" commit --quiet -m "chore(release): $APP_NAME $version (build $build)" -- "$PROJECT_FILE" \
        || die "cannot commit $PROJECT_FILE; nothing was published"
    act git -C "$root" tag -a "$tag" -m "$APP_NAME $version (build $build)" \
        || die "cannot tag the release commit; nothing was published ($undo)"
    act git -C "$root" push --quiet "$RELEASES_REMOTE" "refs/tags/$tag" \
        || die "cannot push tag $tag to $RELEASES_REMOTE; nothing was published ($undo)"
}

# build_sign_notarize <version> <build number> <log>: the steps dist and notarize share, into $out, $zip, $dmg and
# $app. A dry run signs without a timestamp and only zips; a real run signs with the secure timestamp, notarizes and
# staples. Either way the zip must pass its check (no AppleDouble entries, a plainly unzipped app verifies), then the
# disk image is made from the (stapled) app.
build_sign_notarize() {
    build_release "$1" "$2" "$3"
    if [ "$dry_run" -eq 1 ]; then
        copy_and_sign "$out" "$1" "$2" --no-timestamp
        step "Zip (dry run: not notarized)"
        "$DEVELOPER_ID" zip "$app" "$zip" || die "the zip failed"
        made "$zip"
        "$DEVELOPER_ID" check-zip "$zip" || die "the zip failed its check; it must not be released"
    else
        copy_and_sign "$out" "$1" "$2"
        step "Notarization"
        "$DEVELOPER_ID" notarize "$app" "$zip" --keychain-profile "$notary_profile" || die "notarization failed"
        made "$zip"
        "$DEVELOPER_ID" check "$app" --developer-id --notarized || die "the notarized app failed its check"
        "$DEVELOPER_ID" check-zip "$zip" --notarized || die "the zip failed its check; it must not be released"
    fi
    disk_image
}

# The disk image of first downloads: made from the app, signed (no timestamp in a dry run), then (real run) notarized
# and stapled. The zip stays the Sparkle update asset.
disk_image() {
    local no_timestamp=""
    [ "$dry_run" -eq 0 ] || no_timestamp=--no-timestamp
    step "Disk image $(basename "$dmg")${no_timestamp:+ (dry run: not notarized)}"
    "$DEVELOPER_ID" dmg "$app" "$dmg" --team-id "$team_id" --volname "$APP_NAME $version" ${no_timestamp:+"$no_timestamp"} \
        || die "the disk image failed"
    made "$dmg"
    [ "$dry_run" -eq 0 ] || return 0
    "$DEVELOPER_ID" notarize-dmg "$dmg" --keychain-profile "$notary_profile" || die "notarization of $dmg failed"
}

cmd_dist() {
    local arg steps legacy_steps
    version=""
    for arg in "$@"; do
        case "$arg" in
            --dry-run) dry_run=1 ;;
            --republish) republish=1 ;;
            -*) usage "unknown option $arg" ;;
            *) [ -z "$version" ] || usage "dist takes one version"; version=$arg ;;
        esac
    done
    [ -n "$version" ] || usage "dist needs a version (x.y.z)"
    load_conf
    # Dry run: build, signature, zip, disk image, appcast, release checks, publish; a real run adds the feed download, notarization
    # (instead of the plain zip) and sign_update; a new release (not a republish) adds the commit-and-tag step; the
    # legacy repo (bridge) adds its publish step and, in a real run, its checkout.
    steps=7 legacy_steps=1
    [ "$dry_run" -eq 1 ] || { steps=9; legacy_steps=2; }
    [ "$republish" -eq 1 ] || steps=$((steps + 1))
    [ -z "$legacy_repo" ] || steps=$((steps + legacy_steps))
    style_steps dist "$steps"
    preflight
    out="$DIST_DIR/$version"
    zip="$out/$(zip_name)"
    dmg="$out/$(dmg_name)"
    { rm -rf "$out" && mkdir -p "$out"; } || die "cannot create $out"
    build_sign_notarize "$version" "$build" "$BUILD_DIR/logs/dist.log"
    write_appcast
    release_checks
    plan="$out/publish-plan.txt"
    if [ "$dry_run" -eq 1 ]; then
        printf '# Publish commands of a real run (dry run: none of them was run)\n' > "$plan"
        made "$plan"
    fi
    publish
    finish_dist
}

# The checks of the package before anything is published (brief RELCHECK items 3 and 4); a failure stops the run.
release_checks() {
    local extra=()
    step "Release checks (quarantine path, minimum macOS, versions, previous release, smoke launch)"
    [ ! -d "$PREVIOUS_DIR/$APP_NAME.app" ] || extra+=(--previous-app "$PREVIOUS_DIR/$APP_NAME.app")
    [ "$dry_run" -eq 1 ] || extra+=(--notarized)
    "$RELEASE_CHECKS" package "$zip" "$dmg" --item "$out/appcast-item.xml" --version "$version" --build "$build" \
        ${extra[@]+"${extra[@]}"} || die "the release checks failed; nothing was published"
    "$SMOKE_LAUNCH" "$zip" || die "the smoke launch failed; nothing was published"
}

cmd_notarize() {
    local arg
    for arg in "$@"; do
        case "$arg" in
            --dry-run) dry_run=1 ;;
            *) usage "notarize takes only --dry-run, not $arg" ;;
        esac
    done
    load_conf
    [ "$dry_run" -eq 1 ] || [ -n "$notary_profile" ] || die "KITE_NOTARY_PROFILE is empty in $conf"
    version=$(project_value MARKETING_VERSION)
    [ -n "$version" ] || die "no MARKETING_VERSION in $PROJECT_FILE"
    build=$("${BUILD_NUMBER[@]}" next "$root/$PROJECT_FILE") || exit 1
    # Build and signature, then zip and printed commands (dry run) or notarization, then the disk image.
    if [ "$dry_run" -eq 1 ]; then style_steps dist 5; else style_steps dist 4; fi
    out="$NOTARIZE_DIR/$version"
    zip="$out/$(zip_name)"
    dmg="$out/$(dmg_name)"
    { rm -rf "$out" && mkdir -p "$out"; } || die "cannot create $out"
    build_sign_notarize "$version" "$build" "$BUILD_DIR/logs/notarize.log"
    if [ "$dry_run" -eq 1 ]; then
        step "Notarize and staple commands of a real run (dry run: none of them was run)"
        printf '  %s\n' "$(printf '%q ' "$DEVELOPER_ID" notarize "$app" "$zip" --keychain-profile "$notary_profile")"
        printf '  %s\n' "$(printf '%q ' xcrun stapler staple "$app")"
        printf '  %s\n' "$(printf '%q ' xcrun stapler validate "$app")"
        printf '  %s\n' "$(printf '%q ' "$DEVELOPER_ID" notarize-dmg "$dmg" --keychain-profile "$notary_profile")"
        style_ok "dist: dry run: nothing was notarized; $PROJECT_FILE is unchanged"
    else
        style_ok "dist: notarized and stapled $app (build $build); nothing was published; $PROJECT_FILE is unchanged"
    fi
    list_files
}

finish_dist() {
    if [ "$dry_run" -eq 1 ]; then
        cat "$plan"
        style_ok "dist: dry run: nothing was notarized, signed for Sparkle or published; $PROJECT_FILE is unchanged"
    elif [ "$republish" -eq 1 ]; then
        style_ok "dist: republished v$version as build $build; $PROJECT_FILE now has CURRENT_PROJECT_VERSION $build; commit it"
    else
        style_ok "dist: published v$version; $PROJECT_FILE now has MARKETING_VERSION $version and" \
            "CURRENT_PROJECT_VERSION $build; commit it"
    fi
    list_files
}

main() {
    [ $# -ge 1 ] || usage "no command"
    local command=$1
    shift
    cd "$root" || die "cannot enter $root"
    case "$command" in
        verify-sign) cmd_verify_sign "$@" ;;
        dist) cmd_dist "$@" ;;
        notarize) cmd_notarize "$@" ;;
        *) usage "unknown command $command" ;;
    esac
}

main "$@"
