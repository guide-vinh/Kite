#!/bin/bash
# PROBE (brief TESTFOCUS3, probe ref only, never merged): the key-window / first-responder suspects, 5 runs on the
# hosted runner with the test host as make test runs it (accessory, offscreen, never activated).
set -uo pipefail
suites="CommitFocusReturnWindowTests CoordinatorIntroAccessibilityHostedTests DiffCommandWFocusTests EditorAreaTerminalTabsHostedTests FileTreeClickFocusHostedTests HubHandoffSheetHostedTests MarkdownPreviewFocusTests MenuBarFocusRingTests PopupFocusRestoreTests PopupLateFieldFocusTests ProjectSwitchCardFocusHostedTests ProjectSwitchFocusHostedTests ProjectSwitchHiddenFocusHostedTests RunPanelHostedTests SessionsBoardHostedTests TerminalAgentPickerHostedTests TerminalAgentTurnJumpHostedTests TerminalImageViewerHostedTests TerminalNotificationClickHostedTests TerminalPanelButtonsHostedTests TerminalPillInteractionHostedTests TerminalResumeBarHostedTests TerminalScrollbackHostedTests ToolWindowsFocusFallbackWindowTests ToolWindowsFocusTests WorktreeLatencyHostedTests WorktreeRemovalHostedTests WorktreeSheetHostedTests "
only=()
for s in $suites; do only+=("-only-testing:KiteTests/$s"); done
mkdir -p build/logs/probe
make generate > build/logs/probe/generate.log 2>&1 || { echo "generate failed"; tail -20 build/logs/probe/generate.log; exit 1; }
xcb=(xcodebuild -project Kite.xcodeproj -scheme Kite -configuration Debug -destination 'platform=macOS'
    -derivedDataPath "$(scripts/derived-data-path.sh)" -clonedSourcePackagesDirPath build/SourcePackages
    -disableAutomaticPackageResolution)
"${xcb[@]}" -resolvePackageDependencies > build/logs/probe/resolve.log 2>&1 || true
"${xcb[@]}" build-for-testing > build/logs/probe/build.log 2>&1 || { echo "build failed"; grep -m20 'error:' build/logs/probe/build.log; exit 1; }
for i in 1 2 3 4 5; do
    TEST_RUNNER_KITE_TEST_HOST_SCREEN=offscreen KITE_SKIP_TIMING_BUDGET_TESTS=1 TEST_RUNNER_KITE_SKIP_TIMING_BUDGET_TESTS=1 \
        "${xcb[@]}" test-without-building "${only[@]}" < /dev/null > "build/logs/probe/run-$i.log" 2>&1
    echo "run $i exit $? passed $(grep -ac '^✔ Test .* passed' build/logs/probe/run-$i.log) failed $(grep -ac '^✘ Test .* failed' build/logs/probe/run-$i.log)"
    grep -aE '^✘ Test .*(failed|recorded an issue)' "build/logs/probe/run-$i.log" | cut -c1-260 | sed "s/^/run $i: /"
done | tee build/logs/probe/summary.txt
exit 0
