#!/bin/bash
# Post-publish probe of the Sparkle feed (brief RELCHECK item 5), run by scripts/release.sh after a real release and
# usable by hand. It reads what installed copies read, over the network, read-only (curl; no gh, no keychain):
#
# Usage:
#   scripts/feed-probe.sh --feed-url <url> --version <x.y.z> --build <n> --public-key <SUPublicEDKey, base64>
#       [--legacy-feed-url <url> --legacy-version <x.y.z>]
#     1. GET the feed (the SUFeedURL of the built app): HTTP 200, and its item with the highest build
#        (dist-tool.py feed-latest, the one Sparkle offers) is <x.y.z> build <n>. Retried PROBE_ATTEMPTS times,
#        PROBE_DELAY seconds apart, while the answer is not 200 or still the older feed (GitHub's latest-release
#        redirect may lag for a moment).
#     2. GET its enclosure: HTTP 200 and exactly the enclosure's length in bytes.
#     3. The item's sparkle:edSignature verifies the download with <public key> (scripts/ed25519-verify.py; the key
#        is the SUPublicEDKey of the previous published app, never read from the keychain).
#     4. The download passes `scripts/developer-id.sh check-zip --notarized` (no AppleDouble entries; the plainly
#        unzipped app verifies, is stapled and passes spctl).
#     5. With --legacy-feed-url: that feed answers 200, its latest item is <legacy version>, and that item's
#        enclosure answers 200 (HEAD, redirects followed): copies that still read the old feed can update.
# Overrides (tests): KITE_PROBE_ATTEMPTS, KITE_PROBE_DELAY (seconds).
# Exit status: 0 when every check passes, 1 on a failed check, 2 on bad arguments.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly DIST_TOOL=(python3 -I "$script_dir/dist-tool.py")
readonly VERIFY=(python3 -I "$script_dir/ed25519-verify.py")
readonly DEVELOPER_ID="$script_dir/developer-id.sh"
readonly PROBE_ATTEMPTS=${KITE_PROBE_ATTEMPTS:-6}
readonly PROBE_DELAY=${KITE_PROBE_DELAY:-10}
readonly CURL_TIMEOUT=60
readonly DOWNLOAD_TIMEOUT=600
readonly HTTP_OK=200

work=""
# shellcheck disable=SC2329 # invoked through the EXIT trap
cleanup() { [ -z "$work" ] || rm -rf "$work"; }
trap cleanup EXIT

die() { echo "feed-probe: $1" >&2; exit "${2:-1}"; }
usage() { die "$1 (see the usage at the top of $0)" 2; }
ok() { echo "feed-probe: $1"; }

# get <url> <out file> <timeout>: prints the final HTTP status (000 when there was no answer).
get() { curl -sS -L --max-time "$3" -o "$2" -w '%{http_code}' "$1" 2> /dev/null || true; }
# head_status <url>: the final HTTP status of a HEAD request, redirects followed.
head_status() { curl -sS -I -L --max-time "$CURL_TIMEOUT" -o /dev/null -w '%{http_code}' "$1" 2> /dev/null || true; }

# fetch_feed: sets latest (the feed-latest fields) once the feed answers 200 with the new version as its latest item.
fetch_feed() {
    local attempt=1 status seen=""
    while :; do
        latest=""
        status=$(get "$feed_url" "$work/feed.xml" "$CURL_TIMEOUT")
        if [ "$status" = "$HTTP_OK" ] && latest=$("${DIST_TOOL[@]}" feed-latest "$work/feed.xml" 2>&1); then
            seen="$(cut -f1 <<< "$latest") (build $(cut -f2 <<< "$latest"))"
            [ "$seen" != "$version (build $build)" ] || break
        else
            seen="HTTP $status${latest:+: $latest}"
        fi
        [ "$attempt" -lt "$PROBE_ATTEMPTS" ] || die "the feed $feed_url does not offer $version (build $build) after $PROBE_ATTEMPTS attempts; it offers $seen"
        echo "feed-probe: the feed offers $seen, not yet $version (build $build); trying again in ${PROBE_DELAY}s"
        sleep "$PROBE_DELAY"
        attempt=$((attempt + 1))
    done
    ok "feed: HTTP 200; its latest item is $version (build $build)"
}

check_download() {
    local url length signature status size zip="$work/download.zip"
    url=$(cut -f3 <<< "$latest")
    length=$(cut -f4 <<< "$latest")
    signature=$(cut -f5 <<< "$latest")
    status=$(get "$url" "$zip" "$DOWNLOAD_TIMEOUT")
    [ "$status" = "$HTTP_OK" ] || die "the enclosure $url answers HTTP $status"
    size=$(stat -f %z "$zip") || die "cannot read the size of the download"
    [ "$size" = "$length" ] || die "the download of $url has $size bytes; the feed says $length"
    ok "enclosure: HTTP 200, $size bytes as the feed says"
    "${VERIFY[@]}" "$public_key" "$signature" "$zip" > /dev/null \
        || die "the sparkle:edSignature of $url does not verify with the previous release's SUPublicEDKey"
    ok "signature: the download verifies with the previous release's SUPublicEDKey"
    "$DEVELOPER_ID" check-zip "$zip" --notarized || die "the downloaded zip fails its check"
    ok "download: the zip check passes (no AppleDouble entries; stapled, spctl accepts the app)"
}

check_legacy() {
    local status legacy url
    status=$(get "$legacy_feed_url" "$work/legacy.xml" "$CURL_TIMEOUT")
    [ "$status" = "$HTTP_OK" ] || die "the legacy feed $legacy_feed_url answers HTTP $status"
    legacy=$("${DIST_TOOL[@]}" feed-latest "$work/legacy.xml") || die "the legacy feed $legacy_feed_url is not readable"
    [ "$(cut -f1 <<< "$legacy")" = "$legacy_version" ] \
        || die "the legacy feed's latest item is $(cut -f1 <<< "$legacy"), not $legacy_version"
    url=$(cut -f3 <<< "$legacy")
    status=$(head_status "$url")
    [ "$status" = "$HTTP_OK" ] || die "the legacy feed's $legacy_version enclosure $url answers HTTP $status"
    ok "legacy feed: HTTP 200; its $legacy_version enclosure answers 200"
}

main() {
    feed_url="" version="" build="" public_key="" legacy_feed_url="" legacy_version="" latest=""
    while [ $# -gt 0 ]; do
        [ $# -ge 2 ] || usage "$1 needs a value"
        case "$1" in
            --feed-url) feed_url=$2 ;;
            --version) version=$2 ;;
            --build) build=$2 ;;
            --public-key) public_key=$2 ;;
            --legacy-feed-url) legacy_feed_url=$2 ;;
            --legacy-version) legacy_version=$2 ;;
            *) usage "unknown option $1" ;;
        esac
        shift 2
    done
    [ -n "$feed_url" ] && [ -n "$version" ] && [ -n "$build" ] && [ -n "$public_key" ] \
        || usage "--feed-url, --version, --build and --public-key are required"
    [ -z "$legacy_feed_url" ] || [ -n "$legacy_version" ] || usage "--legacy-feed-url needs --legacy-version"
    [[ "$PROBE_ATTEMPTS" =~ ^[1-9][0-9]*$ ]] && [[ "$PROBE_DELAY" =~ ^[0-9]+$ ]] || usage "bad probe attempts or delay"
    work=$(mktemp -d) || die "mktemp failed"
    fetch_feed
    check_download
    [ -z "$legacy_feed_url" ] || check_legacy
    ok "passed: $feed_url offers $version (build $build), signed and downloadable"
}

main "$@"
