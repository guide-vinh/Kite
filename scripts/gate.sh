#!/bin/bash
# TIMINGLEAK experiment only: build for testing, then ProjectWindowReleaseTests alone x4.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root" || exit 1
mkdir -p build/logs/gate
make generate > /dev/null 2>&1
xcodebuild -project Kite.xcodeproj -scheme Kite -configuration Debug -destination 'platform=macOS' \
    -derivedDataPath "$(scripts/derived-data-path.sh)" -clonedSourcePackagesDirPath build/SourcePackages \
    -disableAutomaticPackageResolution build-for-testing > build/logs/gate/bft.log 2>&1
echo "build-for-testing exit $?"; grep -E "error:" build/logs/gate/bft.log | head
for i in 1 2 3 4; do
    echo "==== DIAG run $i"
    TEST_RUNNER_KITE_TEST_HOST_SCREEN=offscreen KITE_SKIP_TIMING_BUDGET_TESTS=1 TEST_RUNNER_KITE_SKIP_TIMING_BUDGET_TESTS=1 \
        xcodebuild -project Kite.xcodeproj -scheme Kite -configuration Debug -destination 'platform=macOS' \
        -derivedDataPath "$(scripts/derived-data-path.sh)" -clonedSourcePackagesDirPath build/SourcePackages \
        -disableAutomaticPackageResolution test-without-building -only-testing:KiteTests/ProjectWindowReleaseTests \
        < /dev/null 2>&1 | grep -vE "cfprefsd|^\s*$" | grep -A400 -E "aHostedWindowClosedAtOnceIsReleased\(\) started" \
        | grep -B2000 -m1 -E "Test aHostedWindowClosedAtOnceIsReleased\(\) (passed|failed)"
done
echo "GATE | REPORT   | experiment          | exit 0   | TIMINGLEAK" > build/gate-summary.txt
