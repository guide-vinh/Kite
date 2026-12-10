#!/bin/bash
# REPORT ONLY (brief TESTFOCUS): records which app is frontmost while tests run, so a test host (Kite.app run by
# xcodebuild for KiteTests, or a package test process) that takes the front from the person's apps is counted, not
# guessed. Read-only: `lsappinfo front` and `lsappinfo info` only; no Apple Events, no keys, no clicks, no activation.
#
#   scripts/check-test-focus.sh record <samples> <stop-file> [<log>...]
#       Every $TEST_FOCUS_INTERVAL seconds (default 0.5) until <stop-file> exists, appends one tab-separated line to
#       <samples>: epoch seconds, bundle id, pid, executable path, and the last "Test/Suite ... started" line of the
#       most recently written <log> (which test was running then).
#   scripts/check-test-focus.sh summary <samples> [<checkout root>]
#       Prints one line: total samples, samples with a test host in front, the distinct tests running then; then the
#       samples with a test host in front, one per line. Exit 0 always (report only).
# Kite's test host is a front app whose executable is in this checkout's DerivedData folder (scripts/derived-data-path.sh
# <checkout root>: the Kite.app xcodebuild launches for KiteTests in this run) or in this checkout (a package's .build
# folder), or an xctest / swiftpm-testing-helper process whose command line names this checkout (a package test of this
# run). Judged by path only, never by bundle id: the person's installed Kite (/Applications/Kite.app) and any other app,
# even another project's xcodebuild product, are "other apps", named with their counts but never counted as Kite's.
set -uo pipefail

interval=${TEST_FOCUS_INTERVAL:-0.5}

# Prints "<bundle id>\t<pid>\t<executable path>" of the front app ("-" for what lsappinfo does not know).
front_app() {
    local asn info bundle pid exe
    asn=$(lsappinfo front 2> /dev/null | head -1)
    if [ -z "$asn" ] || [ "$asn" = "[ NULL ]" ]; then
        printf -- '-\t-\t-\n'
        return
    fi
    info=$(lsappinfo info "$asn" 2> /dev/null)
    bundle=$(sed -nE 's/.*bundleID="([^"]*)".*/\1/p' <<< "$info" | head -1)
    pid=$(sed -nE 's/.*pid = ([0-9]+).*/\1/p' <<< "$info" | head -1)
    exe=$(sed -nE 's/.*executable path="([^"]*)".*/\1/p' <<< "$info" | head -1)
    # A package test helper is told apart by the test bundle on its command line (read-only ps).
    case "$exe" in
        */xctest | */swiftpm-testing-helper) [ -n "$pid" ] && exe="$exe -- $(ps -o args= -p "$pid" 2> /dev/null | tr '\t' ' ')" ;;
    esac
    printf '%s\t%s\t%s\n' "${bundle:--}" "${pid:--}" "${exe:--}"
}

# Prints the last started test or suite of the most recently written log among the arguments.
running_test() {
    local newest="" log
    for log in "$@"; do
        [ -f "$log" ] || continue
        if [ -z "$newest" ] || [ "$log" -nt "$newest" ]; then newest=$log; fi
    done
    [ -n "$newest" ] || { echo "-"; return; }
    local line
    line=$(tail -c 65536 "$newest" 2> /dev/null | grep -aE '(Test|Suite) .* started' | tail -1 \
        | sed -E 's/^[^A-Za-z]*//' | tr '\t' ' ' | cut -c1-200)
    printf '%s: %s\n' "$(basename "$newest")" "${line:--}"
}

record() { # <samples> <stop-file> [<log>...]
    local samples=$1 stop=$2
    shift 2
    mkdir -p "$(dirname "$samples")"
    : > "$samples"
    while [ ! -e "$stop" ]; do
        local logs=("$@") extra=()
        # Globs given quoted are expanded on every sample, so logs created later are seen.
        local pattern
        for pattern in "${logs[@]}"; do
            # shellcheck disable=SC2206 # deliberate glob expansion
            extra+=($pattern)
        done
        printf '%s\t%s\t%s\n' "$(date +%s)" "$(front_app)" "$(running_test "${extra[@]+"${extra[@]}"}")" >> "$samples"
        sleep "$interval"
    done
}

summary() { # <samples> [<checkout root>]
    local samples=$1 root=${2:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)} derived
    derived=$("$root/scripts/derived-data-path.sh" "$root" 2> /dev/null) || derived="-"
    if [ ! -s "$samples" ]; then
        echo "test-focus: no samples"
        return 0
    fi
    awk -F'\t' -v derived="$derived" -v root="$root" '
        function host(exe) {
            if (exe ~ /\/(xctest|swiftpm-testing-helper) -- /) return index(exe, root "/") > 0
            return (derived != "-" && index(exe, derived "/") == 1) || index(exe, root "/") == 1
        }
        { total++ }
        host($4) { hits++; lines[hits] = $0; if (!($5 in seen)) { seen[$5] = 1; tests[++n] = $5 }; next }
        { others[$2]++ }
        END {
            other = ""
            if (length(others) == 0) other = "none"
            for (a in others) other = other sprintf("%s%s=%d", other == "" ? "" : ", ", a, others[a])
            printf "test-focus: %d samples, %d with Kite'"'"'s test host in front (%d distinct running tests); other apps in front: %s\n", \
                total, hits + 0, n + 0, other
            for (i = 1; i <= hits; i++) print "  host-front " lines[i]
        }' "$samples"
    return 0
}

case "${1:-}" in
    record)
        [ "$#" -ge 3 ] || { echo "usage: $0 record <samples> <stop-file> [<log>...]" >&2; exit 2; }
        shift
        record "$@"
        ;;
    summary)
        [ "$#" -ge 2 ] || { echo "usage: $0 summary <samples> [<checkout root>]" >&2; exit 2; }
        shift
        summary "$@"
        ;;
    *)
        echo "usage: $0 record <samples> <stop-file> [<log>...] | summary <samples> [<checkout root>]" >&2
        exit 2
        ;;
esac
