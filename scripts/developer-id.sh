#!/bin/bash
# Developer ID signing and notarization of Kite.app (brief N1), used by `make verify-sign` and `make dist`
# (scripts/dist.sh). No identity name, Apple ID or password is ever stored here: the identity is resolved at run time
# from `security find-identity` by team id, and notarization reads its credentials from a notarytool keychain profile
# on this Mac (`xcrun notarytool store-credentials <profile>`, a one-time step of the user).
#
# Usage:
#   scripts/developer-id.sh identity --team-id <TEAM> [--keychain <file>]
#       Prints the SHA-1 of the one valid "Developer ID Application" identity of that team.
#   scripts/developer-id.sh parse-identity --team-id <TEAM>
#       The same, from `security find-identity -v -p codesigning` output on stdin (pure; used by the tests).
#   scripts/developer-id.sh sign <App.app> (--team-id <TEAM> | --identity <sha1|->) [--keychain <file>] [--no-timestamp]
#       Re-signs the nested code inside-out (symlinks skipped; every item keeps its own entitlements), then the app
#       itself with no entitlements (drops the get-task-allow of the ad-hoc build). Hardened runtime everywhere; secure
#       timestamp unless --no-timestamp (`make verify-sign` passes it, so an agent run asks Apple's timestamp server
#       nothing). Signs in place.
#   scripts/developer-id.sh check <App.app> [--developer-id] [--notarized]
#       codesign --verify --deep --strict; hardened runtime on and no get-task-allow on the app and on every nested
#       item; with --developer-id the first authority must be a Developer ID Application certificate. spctl --assess
#       always runs and is printed; it must accept only with --notarized (a signed but not notarized app is rejected,
#       as expected).
#   scripts/developer-id.sh notarize <App.app> <out.zip> --keychain-profile <name>
#       Submits a zip of the app and waits (NOTARY_TIMEOUT, default 30m); prints Apple's log when not accepted.
#       Then staples, validates, assesses with spctl and writes the stapled app to <out.zip>.
# Exit status: 0 on success, 1 on a failed step, 2 on bad arguments.
set -u

readonly CERT_KIND="Developer ID Application"
readonly NOTARY_TIMEOUT="${NOTARY_TIMEOUT:-30m}"
# Folders of a macOS bundle that may hold nested code (signed before the bundle that contains them).
readonly NESTED_CODE_DIRS="Frameworks PlugIns Helpers XPCServices Library/LoginItems Library/SystemExtensions"

die() { echo "developer-id: $1" >&2; exit "${2:-1}"; }
usage() { die "$1 (see the usage at the top of $0)" 2; }

check_team_id() {
    [ -n "$1" ] || usage "the team id is empty (make: set KITE_TEAM_ID)"
    [[ "$1" =~ ^[A-Z0-9]{10}$ ]] || usage "the team id must be 10 upper-case letters or digits"
}

check_app() {
    [ -n "$1" ] || usage "no app given"
    [ -d "$1/Contents/MacOS" ] || die "no app bundle at $1"
}

# Reads find-identity output on stdin; prints the distinct SHA-1s of valid identities of kind CERT_KIND for team $1.
identity_hashes() {
    sed -nE "s/^[[:space:]]*[0-9]+\) ([0-9A-F]{40}) \"$CERT_KIND: .* \\($1\\)\"\$/\\1/p" | sort -u
}

parse_identity() { # <team id>; find-identity output on stdin
    local hashes count
    hashes=$(identity_hashes "$1")
    count=$(printf '%s' "$hashes" | grep -c .)
    [ "$count" -eq 1 ] && { echo "$hashes"; return 0; }
    if [ "$count" -eq 0 ]; then
        die "no valid \"$CERT_KIND\" identity for team $1 (security find-identity -v -p codesigning)"
    fi
    die "$count valid \"$CERT_KIND\" identities for team $1; remove the extra one or pass --identity <sha1>:"$'\n'"$hashes"
}

# Shared option parser: sets team_id, identity, keychain, timestamp, profile, want_developer_id, want_notarized and
# positional (the remaining arguments, space-free paths are not assumed: kept in the positional array).
parse_options() {
    team_id="" identity="" keychain="" timestamp=1 profile="" want_developer_id=0 want_notarized=0
    positional=()
    while [ $# -gt 0 ]; do
        case "$1" in
            --team-id) [ $# -ge 2 ] || usage "--team-id needs a value"; team_id=$2; shift 2 ;;
            --identity) [ $# -ge 2 ] && [ -n "$2" ] || usage "--identity needs a value"; identity=$2; shift 2 ;;
            --keychain) [ $# -ge 2 ] && [ -n "$2" ] || usage "--keychain needs a value"; keychain=$2; shift 2 ;;
            --keychain-profile) [ $# -ge 2 ] && [ -n "$2" ] || usage "--keychain-profile needs a value"; profile=$2; shift 2 ;;
            --no-timestamp) timestamp=0; shift ;;
            --developer-id) want_developer_id=1; shift ;;
            --notarized) want_notarized=1; shift ;;
            -*) usage "unknown option $1" ;;
            *) positional+=("$1"); shift ;;
        esac
    done
}

find_identity_output() {
    if [ -n "$keychain" ]; then
        security find-identity -v -p codesigning "$keychain"
    else
        security find-identity -v -p codesigning
    fi
}

resolve_identity() {
    local listing
    check_team_id "$team_id"
    listing=$(find_identity_output) || die "security find-identity failed"
    printf '%s\n' "$listing" | parse_identity "$team_id"
}

# Exits 0 if the file $1 is the main executable of the bundle that holds it (signed with that bundle, not alone):
# <bundle>/Contents/MacOS/<exe> or <name>.framework/Versions/<v>/<exe>, named by the bundle's CFBundleExecutable.
is_bundle_main_executable() {
    local file=$1 parent plist
    parent=${file%/*}
    case "$parent" in
        */Contents/MacOS) plist="${parent%/MacOS}/Info.plist" ;;
        *.framework/Versions/*) plist="$parent/Resources/Info.plist" ;;
        *) return 1 ;;
    esac
    [ -f "$plist" ] || return 1
    [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$plist" 2>/dev/null)" = "${file##*/}" ]
}

# Prints the nested code of the app, deepest first (so every container is signed after what it contains). Symlinks
# (a framework's `Versions/Current`, `Sparkle -> Versions/Current/Sparkle`) are skipped: their targets are listed.
# Plain executables must be Mach-O; a bundle's own main executable is left to its bundle.
nested_code() {
    local dir item
    for dir in $NESTED_CODE_DIRS; do
        [ -d "$1/Contents/$dir" ] || continue
        find "$1/Contents/$dir" ! -type l \( -name '*.framework' -o -name '*.app' -o -name '*.xpc' -o -name '*.appex' \
            -o -name '*.systemextension' -o -name '*.dylib' -o \( -type f -perm +111 \) \) -print
    done | while IFS= read -r item; do
        if [ -f "$item" ]; then
            file -b "$item" | grep -q 'Mach-O' || continue
            is_bundle_main_executable "$item" && continue
        fi
        printf '%s\n' "$item"
    done | awk '{ print gsub("/", "/") "\t" $0 }' | sort -rn -k1,1 | cut -f2-
}

sign_one() { # <path> nested|app
    local args=(--force --sign "$identity" --options runtime)
    [ -n "$keychain" ] && args+=(--keychain "$keychain")
    if [ "$timestamp" -eq 1 ]; then args+=(--timestamp); else args+=(--timestamp=none); fi
    # Nested items keep their own entitlements (Sparkle's XPC services); the app is signed with none.
    [ "$2" = nested ] && args+=(--preserve-metadata=entitlements)
    codesign "${args[@]}" "$1" || die "codesign failed for $1"
}

cmd_sign() {
    parse_options "$@"
    [ ${#positional[@]} -eq 1 ] || usage "sign takes one app"
    local app=${positional[0]} item
    check_app "$app"
    if [ -n "$identity" ] && [ -n "$team_id" ]; then usage "pass --team-id or --identity, not both"; fi
    [ -n "$identity" ] || identity=$(resolve_identity) || exit $?
    while IFS= read -r item; do
        [ -n "$item" ] && sign_one "$item" nested
    done < <(nested_code "$app")
    sign_one "$app" app
    echo "developer-id: signed $app"
}

# Prints the value of a `codesign -dvv` key (first occurrence) from the text in $1.
display_value() { printf '%s\n' "$1" | sed -n "s/^$2=//p" | head -n 1; }

# Fails unless the code at $1 has the hardened runtime and no get-task-allow entitlement.
check_code() {
    codesign -dvv "$1" 2>&1 | grep -q '^CodeDirectory .*flags=.*runtime' || die "hardened runtime is off in $1"
    case "$(codesign -d --entitlements - --xml "$1" 2>/dev/null)" in
        *get-task-allow*) die "$1 still has the get-task-allow entitlement" ;;
    esac
}

cmd_check() {
    parse_options "$@"
    [ ${#positional[@]} -eq 1 ] || usage "check takes one app"
    local app=${positional[0]} info authority item assess status
    check_app "$app"
    echo "developer-id: codesign --verify --deep --strict --verbose=2 $app"
    codesign --verify --deep --strict --verbose=2 "$app" || die "codesign --verify failed for $app"
    info=$(codesign -dvv "$app" 2>&1) || die "codesign -dvv failed for $app"
    authority=$(display_value "$info" Authority)
    echo "developer-id: authority ${authority:-none (ad hoc)}, team $(display_value "$info" TeamIdentifier)"
    check_code "$app"
    while IFS= read -r item; do
        [ -n "$item" ] && check_code "$item"
    done < <(nested_code "$app")
    if [ "$want_developer_id" -eq 1 ] && [[ "$authority" != "$CERT_KIND: "* ]]; then
        die "$app is not signed with a $CERT_KIND certificate"
    fi
    assess=$(spctl --assess --type execute --verbose=4 "$app" 2>&1)
    status=$?
    echo "developer-id: spctl --assess: $assess"
    if [ "$want_notarized" -eq 1 ] && [ "$status" -ne 0 ]; then die "spctl rejects $app"; fi
    if [ "$want_notarized" -eq 0 ] && [ "$status" -ne 0 ]; then
        echo "developer-id: spctl rejects a signed app until it is notarized (expected here)"
    fi
    echo "developer-id: check passed for $app"
}

plist_value() { printf '%s' "$1" | plutil -extract "$2" raw -o - - 2>/dev/null; }

submit() { # <zip>
    local result status id
    result=$(xcrun notarytool submit "$1" "${auth[@]}" --wait --timeout "$NOTARY_TIMEOUT" --output-format plist) \
        || echo "developer-id: notarytool submit exited non-zero" >&2
    status=$(plist_value "$result" status)
    id=$(plist_value "$result" id)
    echo "developer-id: notarization ${id:-without an id}: ${status:-no status}"
    [ "$status" = "Accepted" ] && return 0
    [ -n "$id" ] && xcrun notarytool log "$id" "${auth[@]}"
    die "notarization was not accepted"
}

cmd_notarize() {
    parse_options "$@"
    [ ${#positional[@]} -eq 2 ] || usage "notarize takes an app and an output zip"
    local app=${positional[0]} out=${positional[1]} work auth
    check_app "$app"
    case "$out" in *.zip) ;; *) usage "the output must end in .zip" ;; esac
    [ -n "$profile" ] || usage "notarize needs --keychain-profile <name> (xcrun notarytool store-credentials)"
    auth=(--keychain-profile "$profile")
    mkdir -p "$(dirname "$out")" || die "cannot create the folder of $out"
    work=$(mktemp -d) || die "mktemp failed"
    trap 'rm -rf "$work"' EXIT
    ditto -c -k --keepParent "$app" "$work/submit.zip" || die "ditto could not zip $app"
    submit "$work/submit.zip"
    xcrun stapler staple "$app" || die "stapler staple failed for $app"
    xcrun stapler validate "$app" || die "stapler validate failed for $app"
    spctl --assess --type execute --verbose=4 "$app" || die "spctl rejects the stapled $app"
    rm -f "$out"
    ditto -c -k --keepParent "$app" "$out" || die "ditto could not write $out"
    echo "developer-id: notarized $out"
}

main() {
    [ $# -ge 1 ] || usage "no command"
    local command=$1
    shift
    case "$command" in
        identity)
            parse_options "$@"
            [ ${#positional[@]} -eq 0 ] || usage "identity takes no positional arguments"
            resolve_identity ;;
        parse-identity)
            parse_options "$@"
            check_team_id "$team_id"
            parse_identity "$team_id" ;;
        sign) cmd_sign "$@" ;;
        check) cmd_check "$@" ;;
        notarize) cmd_notarize "$@" ;;
        *) usage "unknown command $command" ;;
    esac
}

main "$@"
