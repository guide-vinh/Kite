#!/bin/bash
# Developer ID builds and Sparkle releases of Kite on this Mac (brief N1, in the style of Burrow's release.sh).
# Configuration: scripts/dist.conf (team id, notary profile, releases repo). No certificate name, Apple ID or password
# is ever stored or printed.
#
# Usage:
#   scripts/dist.sh verify-sign
#       Release build of project.yml's version and build number (nothing bumped), copied to build/verify-sign/,
#       Developer ID signed with --timestamp=none (no request to Apple), then checked. No notarization.
#   scripts/dist.sh dist <x.y.z> [--dry-run]
#       Release build with MARKETING_VERSION=<x.y.z> (not lower than project.yml's; equal is fine for the first
#       release; a version already released or in the feed is refused) and the next build number (same zero-warning and recorder gates
#       as `make release-build`), copy, Developer ID sign (secure timestamp), check, zip, notarize (keychain profile),
#       staple, validate, spctl, re-zip, Sparkle sign_update, appcast item, then publish to the releases repo:
#       first run only, branch main is created with an empty appcast.xml; then `gh release create` with the zip;
#       then the appcast with the new item is committed and pushed to main. Only after that are the new version and
#       build number written into project.yml (commit it). Output in build/dist/<x.y.z>/.
#       --dry-run: no network at all (no clone, fetch, push, gh, timestamp), no notarization, no sign_update; the
#       appcast item is marked as not signed, the would-be appcast is written next to the zip, the publish commands
#       are printed, project.yml is left unchanged.
#   scripts/dist.sh dist <x.y.z> --republish [--dry-run]
#       Republishes the latest released version with the next build number (release.sh asks first): the same build,
#       signature, notarization, zip and sign_update as above, but the release v<x.y.z> must exist already and the
#       feed must hold its item as its latest version, with a build lower than the new one (checked on the fetched
#       feed before building). Then `gh release upload v<x.y.z> <zip> --clobber` replaces the zip of the existing
#       release (no new release, no tag change), the feed item of that version is replaced (new sparkle:version,
#       length, edSignature, pubDate; the other items kept), committed and pushed to main, and the release notes are
#       updated to the new build. project.yml gets the new build number. A dry run needs the local releases checkout
#       (build/dist/Kite-releases) and prints the item it would replace.
#   scripts/dist.sh notarize [--dry-run]
#       Notarized local build without publishing: Release build of project.yml's current version with the next build
#       number (same gates as `dist`), copy, Developer ID sign (secure timestamp), check, zip, notarize (keychain
#       profile), staple, validate, spctl, re-zip. No Sparkle sign_update, no appcast, no gh, no git clone or push;
#       project.yml is left unchanged. Output in build/notarize/<version>/ (Kite.app, Kite-<version>.zip).
#       --dry-run: everything up to notarization (signed with --timestamp=none), then the notarize and staple
#       commands are printed instead of run (no network).
# Overrides (tests): KITE_DIST_ROOT (repo root), KITE_DIST_CONF (config file), SPARKLE_BIN (folder of sign_update,
# default the SwiftPM artifact under build/SourcePackages), KITE_RELEASES_REMOTE (clone URL of the releases repo).
# Output: numbered step headers ("==> dist [n/total] ..."), green success, yellow warnings, red errors on stderr;
# colors only on a terminal with NO_COLOR unset (scripts/lib/term-style.sh), plain text otherwise.
# Exit status: 0 on success, 1 on a failed step, 2 on bad arguments.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=${KITE_DIST_ROOT:-$(dirname "$script_dir")}
conf=${KITE_DIST_CONF:-$script_dir/dist.conf}

readonly APP_NAME=Kite
readonly PROJECT_FILE=project.yml
readonly BUILD_DIR="$root/build"
readonly DIST_DIR="$BUILD_DIR/dist"
readonly DERIVED_DATA="$BUILD_DIR/DerivedData-dist"
readonly BUILT_APP="$DERIVED_DATA/Build/Products/Release/$APP_NAME.app"
readonly NOTARIZE_DIR="$BUILD_DIR/notarize"
readonly VERIFY_DIR="$BUILD_DIR/verify-sign"
readonly CHECKOUT="$DIST_DIR/$APP_NAME-releases"
readonly SPARKLE_BIN="${SPARKLE_BIN:-$BUILD_DIR/SourcePackages/artifacts/sparkle/Sparkle/bin}"
readonly DEVELOPER_ID="$script_dir/developer-id.sh"
readonly DIST_TOOL=(python3 -I "$script_dir/dist-tool.py")
readonly BUILD_NUMBER=(python3 -I "$script_dir/build-number.py")

# shellcheck source-path=SCRIPTDIR source=lib/term-style.sh
. "$script_dir/lib/term-style.sh"

made_files=()
dry_run=0
republish=0
published_build=""

die() { style_error "dist: $1"; exit "${2:-1}"; }
usage() { die "$1 (see the usage at the top of $0)" 2; }
step() { style_step "$@"; }
made() { made_files+=("$1"); }

# Reads the known keys of the config file (KEY=value lines; nothing is executed).
load_conf() {
    local key value
    team_id="" notary_profile="" releases_repo="" releases_branch="" sparkle_account=""
    [ -f "$conf" ] || die "no config file at $conf"
    while IFS='=' read -r key value; do
        case "$key" in
            KITE_TEAM_ID) team_id=$value ;;
            KITE_NOTARY_PROFILE) notary_profile=$value ;;
            KITE_RELEASES_REPO) releases_repo=$value ;;
            KITE_RELEASES_BRANCH) releases_branch=$value ;;
            KITE_SPARKLE_ACCOUNT) sparkle_account=$value ;;
        esac
    done < <(grep -E '^[A-Z_]+=' "$conf")
    [ -n "$team_id" ] || die "KITE_TEAM_ID is empty in $conf: set the team id of your Developer ID Application identity"
    [[ "$releases_repo" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]] || die "KITE_RELEASES_REPO in $conf must be owner/name"
    [ -n "$releases_branch" ] || die "KITE_RELEASES_BRANCH is empty in $conf"
    [ -n "$sparkle_account" ] || die "KITE_SPARKLE_ACCOUNT is empty in $conf"
    releases_remote=${KITE_RELEASES_REMOTE:-https://github.com/$releases_repo.git}
    feed_url="https://raw.githubusercontent.com/$releases_repo/$releases_branch/appcast.xml"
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
    style_ok "dist: Release build $1 (build $2) passed the warning and recorder gates"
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

# Switches the clean checkout to the releases branch: origin's branch if it exists (remote_has_branch=1), else an
# unborn branch (remote_has_branch=0, first run).
use_releases_branch() {
    local status branch=$releases_branch
    git -C "$CHECKOUT" ls-remote --exit-code --heads origin "$branch" > /dev/null
    status=$?
    if [ "$status" -eq 2 ]; then
        remote_has_branch=0
        git -C "$CHECKOUT" rev-parse --verify --quiet HEAD > /dev/null \
            && die "$CHECKOUT has commits but origin has no branch $branch; remove the checkout and run again"
        git -C "$CHECKOUT" symbolic-ref HEAD "refs/heads/$branch" || die "cannot start branch $branch"
        return 0
    fi
    [ "$status" -eq 0 ] || die "git ls-remote failed for $releases_remote"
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

# The checkout's origin is the releases repo: its configured URL or the one url.insteadOf rules turn it into
# (`remote get-url`, e.g. https rewritten to git@github.com:) names the same repository (dist-tool.py same-repo).
checkout_is_releases_clone() {
    local configured actual
    configured=$(git -C "$CHECKOUT" config --get remote.origin.url) || return 1
    actual=$(git -C "$CHECKOUT" remote get-url origin) || return 1
    "${DIST_TOOL[@]}" same-repo "$releases_remote" "$configured" "$actual"
}

# Real run only: a clean clone of the releases repo in build/dist/, up to date with origin.
prepare_checkout() {
    step "Releases checkout of $releases_repo"
    if [ -d "$CHECKOUT/.git" ]; then
        checkout_is_releases_clone || die "$CHECKOUT is not a clone of $releases_remote"
        git -C "$CHECKOUT" fetch --quiet origin || die "git fetch failed in $CHECKOUT"
    else
        { mkdir -p "$DIST_DIR" && git clone --quiet "$releases_remote" "$CHECKOUT"; } || die "git clone failed"
        made "$CHECKOUT"
    fi
    [ -z "$(git -C "$CHECKOUT" status --porcelain)" ] || die "$CHECKOUT has local changes"
    use_releases_branch
}

# Version and build number; a real run also needs a clean tree (docs/design/ may be dirty), the tools, and no
# release of that version yet.
preflight() {
    local current tree view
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
    [ -z "$tree" ] || die "the working tree is not clean; commit first (a real run writes $PROJECT_FILE at the end)"
    [ -x "$SPARKLE_BIN/sign_update" ] || die "no sign_update in $SPARKLE_BIN (build once, or set SPARKLE_BIN)"
    prepare_checkout
    if view=$(gh release view "v$version" --repo "$releases_repo" 2>&1); then
        [ "$republish" -eq 1 ] || die "release v$version exists already in $releases_repo"
        [ "$remote_has_branch" -eq 1 ] || die "origin has no branch $releases_branch, so no feed item to replace"
        check_republish
        return 0
    fi
    case "$view" in *"release not found"*) ;; *) die "gh release view failed: $view" ;; esac
    [ "$republish" -eq 0 ] || die "there is no release v$version in $releases_repo to republish"
}

# A republish replaces the feed item of the latest version: the feed (fetched, or the local copy in a dry run) must
# hold it, and the new build must be greater than every build in it. Sets published_build.
check_republish() {
    local feed="$CHECKOUT/appcast.xml"
    [ -f "$feed" ] || die "no feed at $feed: a republish replaces an item of the releases repo's feed"
    published_build=$("${DIST_TOOL[@]}" republish-check "$feed" "$version" "$build") \
        || die "cannot republish $version as build $build (feed: $feed)"
    style_warn "dist: republish: replaces the zip of release v$version and its feed item (build $published_build) with build $build"
}

sparkle_signature() {
    local output signature
    output=$("$SPARKLE_BIN/sign_update" --account "$sparkle_account" "$zip") || die "sign_update failed for $zip"
    signature=$(printf '%s\n' "$output" | sed -n 's/.*sparkle:edSignature="\([^"]*\)".*/\1/p' | head -n 1)
    [ -n "$signature" ] || die "sign_update printed no sparkle:edSignature"
    echo "$signature"
}

write_appcast() {
    local min_system length signature feed_args=() signature_args=(--unsigned) replace_args=()
    min_system=$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$app/Contents/Info.plist") \
        || die "no LSMinimumSystemVersion in $app"
    length=$(stat -f %z "$zip") || die "cannot read the size of $zip"
    if [ "$dry_run" -eq 0 ]; then
        step "Sparkle sign_update"
        signature=$(sparkle_signature) || exit 1
        signature_args=(--signature "$signature")
    fi
    [ -f "$CHECKOUT/appcast.xml" ] && feed_args=(--feed "$CHECKOUT/appcast.xml")
    [ "$republish" -eq 1 ] && replace_args=(--replace)
    step "Appcast item $version (build $build${published_build:+, replaces the item of build $published_build})"
    "${DIST_TOOL[@]}" appcast-add ${feed_args[@]+"${feed_args[@]}"} ${replace_args[@]+"${replace_args[@]}"} \
        --out "$out/appcast.xml" \
        --item-out "$out/appcast-item.xml" --title "$APP_NAME" --link "$feed_url" --version "$version" \
        --build "$build" --url "https://github.com/$releases_repo/releases/download/v$version/$APP_NAME-$version.zip" \
        --length "$length" --min-system "$min_system" "${signature_args[@]}" || die "the appcast item was refused"
    made "$out/appcast-item.xml"
    made "$out/appcast.xml"
    cat "$out/appcast-item.xml"
}

# First run only: branch main of the releases repo starts with an empty feed, so `gh release create` can target it
# and the feed never lists a zip that is not uploaded yet.
start_feed() {
    act "${DIST_TOOL[@]}" appcast-new --out "$CHECKOUT/appcast.xml" --title "$APP_NAME" --link "$feed_url" \
        || die "cannot write the empty feed"
    act git -C "$CHECKOUT" add appcast.xml || die "git add failed"
    act git -C "$CHECKOUT" commit --quiet -m "Start the $APP_NAME update feed" || die "git commit failed"
    act git -C "$CHECKOUT" push --quiet -u origin "$releases_branch" || die "cannot push branch $releases_branch"
}

# Republish: the zip of the existing release is replaced (same tag, same asset name), then the feed item. Between the
# two the old feed item no longer matches the zip, so a failed push says how to finish.
publish_republish() {
    local tag="v$version"
    step "Republish $tag to $releases_repo (build $build replaces build $published_build)"
    plan_note "republish of $tag: replaces its zip and the feed item of build $published_build; no new release or tag"
    [ "$dry_run" -eq 0 ] || act git -C "$CHECKOUT" fetch --quiet origin
    act gh release upload "$tag" "$zip" --repo "$releases_repo" --clobber \
        || die "gh release upload failed; the feed was not changed"
    act cp "$out/appcast.xml" "$CHECKOUT/appcast.xml" || die "cannot copy the appcast"
    act git -C "$CHECKOUT" add appcast.xml || die "git add failed"
    act git -C "$CHECKOUT" commit --quiet -m "$APP_NAME $version (build $build, republish)" || die "git commit failed"
    act git -C "$CHECKOUT" push --quiet origin "$releases_branch" \
        || die "the zip of $tag is replaced but the feed is not pushed, so updates fail its signature check until you run: git -C $CHECKOUT push origin $releases_branch"
    act gh release edit "$tag" --repo "$releases_repo" --notes "$APP_NAME $version (build $build)" \
        || style_warn "dist: the release notes of $tag still name the old build (gh release edit failed); the zip and feed are published"
    act "${BUILD_NUMBER[@]}" write "$root/$PROJECT_FILE" "$build" || die "cannot write the build number"
}

publish() {
    local tag="v$version"
    if [ "$republish" -eq 1 ]; then
        publish_republish
        return
    fi
    step "Publish $tag to $releases_repo"
    if [ "$dry_run" -eq 1 ]; then
        [ -d "$CHECKOUT/.git" ] && act git -C "$CHECKOUT" fetch --quiet origin
        [ -d "$CHECKOUT/.git" ] || act git clone --quiet "$releases_remote" "$CHECKOUT"
        plan_note "first run only (origin has no branch $releases_branch yet):"
        start_feed
        plan_note "every run:"
    elif [ "$remote_has_branch" -eq 0 ]; then
        start_feed
    fi
    act gh release create "$tag" "$zip" --repo "$releases_repo" --target "$releases_branch" \
        --title "$APP_NAME $version" --notes "$APP_NAME $version (build $build)" \
        || die "gh release create failed; the feed was not changed"
    act cp "$out/appcast.xml" "$CHECKOUT/appcast.xml" || die "cannot copy the appcast"
    act git -C "$CHECKOUT" add appcast.xml || die "git add failed"
    act git -C "$CHECKOUT" commit --quiet -m "$APP_NAME $version (build $build)" || die "git commit failed"
    act git -C "$CHECKOUT" push --quiet origin "$releases_branch" \
        || die "release $tag exists but the feed is not pushed: git -C $CHECKOUT push origin $releases_branch"
    act "${BUILD_NUMBER[@]}" write "$root/$PROJECT_FILE" "$build" || die "cannot write the build number"
    act "${DIST_TOOL[@]}" write-marketing-version "$root/$PROJECT_FILE" "$version" || die "cannot write the version"
}

# build_sign_notarize <version> <build number> <log>: the steps dist and notarize share, into $out, $zip and $app. A dry
# run signs without a timestamp and only zips; a real run signs with the secure timestamp, notarizes and staples.
build_sign_notarize() {
    build_release "$1" "$2" "$3"
    if [ "$dry_run" -eq 1 ]; then
        copy_and_sign "$out" "$1" "$2" --no-timestamp
        step "Zip (dry run: not notarized)"
        ditto -c -k --keepParent "$app" "$zip" || die "ditto could not write $zip"
    else
        copy_and_sign "$out" "$1" "$2"
        step "Notarization"
        "$DEVELOPER_ID" notarize "$app" "$zip" --keychain-profile "$notary_profile" || die "notarization failed"
        "$DEVELOPER_ID" check "$app" --developer-id --notarized || die "the notarized app failed its check"
    fi
    made "$zip"
}

cmd_dist() {
    local arg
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
    # Dry run: build, signature, zip, appcast, publish plan; a real run adds checkout, notarization, sign_update.
    if [ "$dry_run" -eq 1 ]; then style_steps dist 5; else style_steps dist 7; fi
    load_conf
    preflight
    out="$DIST_DIR/$version"
    zip="$out/$APP_NAME-$version.zip"
    { rm -rf "$out" && mkdir -p "$out"; } || die "cannot create $out"
    build_sign_notarize "$version" "$build" "$BUILD_DIR/logs/dist.log"
    write_appcast
    plan="$out/publish-plan.txt"
    if [ "$dry_run" -eq 1 ]; then
        printf '# Publish commands of a real run (dry run: none of them was run)\n' > "$plan"
        made "$plan"
    fi
    publish
    finish_dist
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
    # Build and signature, then zip and printed commands (dry run) or notarization.
    if [ "$dry_run" -eq 1 ]; then style_steps dist 4; else style_steps dist 3; fi
    out="$NOTARIZE_DIR/$version"
    zip="$out/$APP_NAME-$version.zip"
    { rm -rf "$out" && mkdir -p "$out"; } || die "cannot create $out"
    build_sign_notarize "$version" "$build" "$BUILD_DIR/logs/notarize.log"
    if [ "$dry_run" -eq 1 ]; then
        step "Notarize and staple commands of a real run (dry run: none of them was run)"
        printf '  %s\n' "$(printf '%q ' "$DEVELOPER_ID" notarize "$app" "$zip" --keychain-profile "$notary_profile")"
        printf '  %s\n' "$(printf '%q ' xcrun stapler staple "$app")"
        printf '  %s\n' "$(printf '%q ' xcrun stapler validate "$app")"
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
