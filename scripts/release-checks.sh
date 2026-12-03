#!/bin/bash
# Package checks of a Kite release before anything is published (brief RELCHECK item 3), run by scripts/dist.sh after
# the zip, the disk image and the appcast item exist. Every failure stops the release. Reads only the files it is
# given (copies them into a temporary folder first); no network of its own, no keychain.
#
# Usage:
#   scripts/release-checks.sh package <zip> <dmg> --item <appcast-item.xml> --version <x.y.z> --build <n>
#       [--previous-app <App.app>] [--notarized]
#     1. Quarantine path of the zip: a copy gets com.apple.quarantine (as a browser download would), is extracted
#        with ditto (which carries the quarantine on, as Archive Utility does) into exactly one app, which must be
#        quarantined; with --notarized `syspolicy_check distribution` must pass on it.
#     2. Quarantine path of the disk image: a quarantined copy; with --notarized
#        `spctl -a -t open --context context:primary-signature` must accept it; it is attached read-only (no Finder
#        window), the one app at its top must pass codesign --verify --deep --strict, with --notarized also
#        `syspolicy_check distribution`, and carry the same version and build as the zip's app. Then it is detached.
#     3. `vtool -show-build` on every Mach-O file of the zip's app: every minimum macOS (minos, or the version of
#        LC_VERSION_MIN_MACOSX) must be at most MAX_MINOS (macOS 14, CLAUDE.md §2).
#     4. Versions: CFBundleShortVersionString == <x.y.z> == the item's sparkle:shortVersionString, and
#        CFBundleVersion == <n> == the item's sparkle:version (the build Sparkle compares).
#     5. With --previous-app (the app of the latest published release): the Team ID (codesign -dvv TeamIdentifier) and
#        SUPublicEDKey of the new app equal the previous app's, so Gatekeeper and Sparkle accept the update. Without
#        it (first release, or a dry run without a local copy) this check is skipped and says so.
#     Without --notarized (dry run) the syspolicy_check and spctl steps are skipped and printed as skipped.
#   scripts/release-checks.sh minos <App.app>
#     Check 3 alone.
# Output: one "release-checks: ..." line per passed check; errors on stderr.
# Exit status: 0 when every check passes, 1 on a failed check, 2 on bad arguments.
set -u

# The oldest macOS Kite supports (CLAUDE.md §2: macOS 14+); no Mach-O in the app may need a newer one.
readonly MAX_MINOS=14.0
readonly QUARANTINE_ATTRIBUTE=com.apple.quarantine
# The flags of a browser download (0081: downloaded, not yet approved), as Safari writes them.
readonly QUARANTINE_FLAGS=0081
readonly QUARANTINE_AGENT=Safari
readonly MACHO_MIME=application/x-mach-binary

temp_dirs=()
mounts=()
# shellcheck disable=SC2329 # invoked through the EXIT trap
cleanup() {
    local mount
    for mount in ${mounts[@]+"${mounts[@]}"}; do
        hdiutil detach -quiet "$mount" > /dev/null 2>&1 || echo "release-checks: could not detach $mount; eject it by hand" >&2
    done
    rm -rf ${temp_dirs[@]+"${temp_dirs[@]}"}
}
trap cleanup EXIT

die() { echo "release-checks: $1" >&2; exit "${2:-1}"; }
usage() { die "$1 (see the usage at the top of $0)" 2; }
ok() { echo "release-checks: $1"; }

new_temp() {
    local dir
    dir=$(mktemp -d) || die "mktemp failed"
    dir=$(cd "$dir" && pwd -P) || die "cannot enter $dir"
    temp_dirs+=("$dir")
    echo "$dir"
}

# PlistBuddy prints "File Doesn't Exist" on stdout (status 0) for a missing file, so the file is checked first.
plist() { [ -f "$1/Contents/Info.plist" ] && /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist" 2> /dev/null; }

# one_app <folder>: prints the one *.app at the top of the folder.
one_app() {
    local apps=("$1"/*.app)
    [ ${#apps[@]} -eq 1 ] && [ -d "${apps[0]}/Contents/MacOS" ] || return 1
    echo "${apps[0]}"
}

quarantine() { # <file>
    xattr -w "$QUARANTINE_ATTRIBUTE" "$QUARANTINE_FLAGS;$(printf '%x' "$(date +%s)");$QUARANTINE_AGENT;" "$1" \
        || die "cannot set $QUARANTINE_ATTRIBUTE on $1"
}

# version_number <x[.y[.z]]>: a comparable integer.
version_number() {
    local major minor patch
    IFS=. read -r major minor patch <<< "$1"
    echo $(((10#${major:-0}) * 1000000 + (10#${minor:-0}) * 1000 + (10#${patch:-0})))
}

# The minimum macOS of every architecture of one Mach-O file, one per line.
minimum_versions() {
    vtool -show-build "$1" 2> /dev/null | awk '
        $1 == "cmd" { command = $2 }
        $1 == "minos" { print $2 }
        $1 == "version" && command == "LC_VERSION_MIN_MACOSX" { print $2 }'
}

cmd_minos() { # <App.app>
    local app=$1 file found=0 versions version bad=""
    [ -d "$app/Contents/MacOS" ] || die "no app bundle at $app"
    while IFS= read -r -d '' file; do
        case "$(file -b --mime-type "$file" | head -n 1)" in "$MACHO_MIME"*) ;; *) continue ;; esac
        found=$((found + 1))
        versions=$(minimum_versions "$file")
        [ -n "$versions" ] || { bad+="${file#"$app"/}: no minimum macOS"$'\n'; continue; }
        while IFS= read -r version; do
            [[ "$version" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]] || { bad+="${file#"$app"/}: minos '$version'"$'\n'; continue; }
            [ "$(version_number "$version")" -le "$(version_number "$MAX_MINOS")" ] \
                || bad+="${file#"$app"/}: minos $version"$'\n'
        done <<< "$versions"
    done < <(find "$app" -type f -print0)
    [ "$found" -gt 0 ] || die "no Mach-O file in $app"
    [ -z "$bad" ] || die "Mach-O files of $app need a macOS newer than $MAX_MINOS:"$'\n'"${bad%$'\n'}"
    ok "minos: $found Mach-O files of $(basename "$app") need at most macOS $MAX_MINOS"
}

item_value() { # <item file> <element>
    sed -n "s/.*<$2>[[:space:]]*\([^<[:space:]]*\)[[:space:]]*<\/$2>.*/\1/p" "$1" | head -n 1
}

check_versions() { # <app> <item>
    local short bundle item_short item_build
    short=$(plist "$1" CFBundleShortVersionString)
    bundle=$(plist "$1" CFBundleVersion)
    item_short=$(item_value "$2" sparkle:shortVersionString)
    item_build=$(item_value "$2" sparkle:version)
    [ "$short" = "$version" ] || die "the app's CFBundleShortVersionString is '$short', not $version"
    [ "$item_short" = "$version" ] || die "the appcast item's sparkle:shortVersionString is '$item_short', not $version"
    [ "$bundle" = "$build" ] || die "the app's CFBundleVersion is '$bundle', not the build $build"
    [ "$item_build" = "$bundle" ] || die "the appcast item's sparkle:version is '$item_build', but the app's CFBundleVersion is '$bundle'"
    ok "versions: app and appcast item are $version (build $build)"
}

team_id() { # <app>
    codesign -dvv "$1" 2>&1 | sed -n 's/^TeamIdentifier=//p' | head -n 1
}

check_previous() { # <new app>
    local new_team old_team new_key old_key
    if [ -z "$previous_app" ]; then
        ok "previous release: skipped (no previous app given: first release, or a dry run without a local copy)"
        return 0
    fi
    [ -d "$previous_app/Contents/MacOS" ] || die "no previous app at $previous_app"
    new_team=$(team_id "$1")
    old_team=$(team_id "$previous_app")
    [ -n "$old_team" ] && [ "$old_team" != "not set" ] || die "the previous app $previous_app has no Team ID"
    [ "$new_team" = "$old_team" ] || die "the new app's Team ID differs from the previous release's; Gatekeeper and Sparkle would refuse the update"
    new_key=$(plist "$1" SUPublicEDKey)
    old_key=$(plist "$previous_app" SUPublicEDKey)
    [ -n "$old_key" ] || die "the previous app $previous_app has no SUPublicEDKey"
    [ "$new_key" = "$old_key" ] || die "the new app's SUPublicEDKey differs from the previous release's; installed copies would refuse its updates"
    ok "previous release: same Team ID and SUPublicEDKey"
}

check_zip_path() { # <zip>: sets zip_app
    local dir copy
    dir=$(new_temp)
    copy="$dir/$(basename "$1")"
    cp "$1" "$copy" || die "cannot copy $1"
    quarantine "$copy"
    ditto -x -k "$copy" "$dir/out" || die "ditto cannot extract $1"
    zip_app=$(one_app "$dir/out") || die "$1 does not hold exactly one app at its top"
    xattr -p "$QUARANTINE_ATTRIBUTE" "$zip_app" > /dev/null 2>&1 \
        || die "the app extracted from the quarantined zip is not quarantined; the Gatekeeper path was not exercised"
    if [ "$notarized" -eq 1 ]; then
        syspolicy_check distribution "$zip_app" || die "syspolicy_check distribution rejects the app of the quarantined zip"
        ok "zip: the quarantined download passes syspolicy_check distribution"
    else
        ok "zip: extracted with quarantine; syspolicy_check skipped (dry run: not notarized)"
    fi
}

check_dmg_path() { # <dmg> <zip app>
    local dir copy mount app
    dir=$(new_temp)
    copy="$dir/$(basename "$1")"
    cp "$1" "$copy" || die "cannot copy $1"
    quarantine "$copy"
    if [ "$notarized" -eq 1 ]; then
        spctl -a -t open --context context:primary-signature -v "$copy" \
            || die "spctl rejects the quarantined disk image $1"
    fi
    mount="$dir/mount"
    mkdir -p "$mount" || die "cannot create $mount"
    hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$mount" "$copy" > /dev/null \
        || die "hdiutil cannot attach $1"
    mounts+=("$mount")
    app=$(one_app "$mount") || die "$1 does not hold exactly one app at its top"
    codesign --verify --deep --strict "$app" || die "the app inside $1 fails codesign --verify --deep --strict"
    [ "$(plist "$app" CFBundleVersion)" = "$(plist "$2" CFBundleVersion)" ] \
        && [ "$(plist "$app" CFBundleShortVersionString)" = "$(plist "$2" CFBundleShortVersionString)" ] \
        || die "the app inside $1 is not the zip's version and build"
    if [ "$notarized" -eq 1 ]; then
        syspolicy_check distribution "$app" || die "syspolicy_check distribution rejects the app inside $1"
        ok "disk image: spctl accepts the quarantined image; its app passes syspolicy_check distribution"
    else
        ok "disk image: its app verifies and matches the zip; spctl and syspolicy_check skipped (dry run: not notarized)"
    fi
}

cmd_package() {
    local zip="" dmg="" item=""
    version="" build="" previous_app="" notarized=0
    while [ $# -gt 0 ]; do
        case "$1" in
            --item) [ $# -ge 2 ] || usage "--item needs a file"; item=$2; shift 2 ;;
            --version) [ $# -ge 2 ] || usage "--version needs a value"; version=$2; shift 2 ;;
            --build) [ $# -ge 2 ] || usage "--build needs a value"; build=$2; shift 2 ;;
            --previous-app) [ $# -ge 2 ] || usage "--previous-app needs an app"; previous_app=$2; shift 2 ;;
            --notarized) notarized=1; shift ;;
            -*) usage "unknown option $1" ;;
            *) if [ -z "$zip" ]; then zip=$1; elif [ -z "$dmg" ]; then dmg=$1; else usage "unexpected argument $1"; fi; shift ;;
        esac
    done
    [ -n "$zip" ] && [ -n "$dmg" ] && [ -n "$item" ] && [ -n "$version" ] && [ -n "$build" ] \
        || usage "package needs <zip> <dmg> --item --version --build"
    [ -f "$zip" ] || die "no zip at $zip"
    [ -f "$dmg" ] || die "no disk image at $dmg"
    [ -f "$item" ] || die "no appcast item at $item"
    check_zip_path "$zip"
    check_versions "$zip_app" "$item"
    cmd_minos "$zip_app"
    check_previous "$zip_app"
    check_dmg_path "$dmg" "$zip_app"
    ok "package checks passed for $(basename "$zip") and $(basename "$dmg")"
}

main() {
    [ $# -ge 1 ] || usage "no command"
    local command=$1
    shift
    case "$command" in
        package) cmd_package "$@" ;;
        minos) [ $# -eq 1 ] || usage "minos takes one app"; cmd_minos "$1" ;;
        *) usage "unknown command $command" ;;
    esac
}

main "$@"
