import LiveCheckCore
import Testing

/// Brief LC4: focus-safe mode (the default of `run`): mode option, the input split, the queue decisions, and how
/// QUEUED lines are counted and reported.
struct FocusSafeModeTests {
    let copy = "com.kite.app.agentcheck"
    let policy = FocusQueuePolicy(poll: .seconds(5), limit: .seconds(60))
    let parser = CommandLineParser(catalog: CheckCatalog())

    @Test func modeDefaultsToFocusSafeAndParses() throws {
        let base = ["run", "--app", "/a/Kite.app", "--lock-owner", "LC4"]
        #expect(try parser.parse(base).mode == .focusSafe)
        #expect(try parser.parse(base + ["--mode", "classic"]).mode == .classic)
        #expect(try parser.parse(base + ["--mode", "focus-safe"]).mode == .focusSafe)
        #expect(throws: UsageError.badMode("quiet")) { try parser.parse(base + ["--mode", "quiet"]) }
        #expect(throws: UsageError.unknownOption("--mode", .explore)) {
            try parser.parse(["explore", "--app", "x", "--owner", "o", "--mode", "classic"])
        }
    }

    @Test func onlyClassicActivates() {
        #expect(RunMode.classic.activatesCopy)
        #expect(!RunMode.focusSafe.activatesCopy)
    }

    @Test func inputSplit() {
        #expect(CheckInputNeed.of("V1.updater") == .readOnly)
        #expect(CheckInputNeed.of("C") == .needsInput)
        #expect(CheckInputNeed.readOnlyIDs.allSatisfy { CheckCatalog().ids.contains($0) })
    }

    @Test func lockedScreenPausesEveryCheck() {
        for need in [CheckInputNeed.readOnly, .needsInput] {
            #expect(policy.start(need, frontmostBundleID: copy, copyBundleID: copy, sessionUsable: false)
                == .pauseLocked)
        }
        #expect(policy.next(frontmostBundleID: copy, copyBundleID: copy, sessionUsable: false, waited: .zero)
            == .pauseLocked)
    }

    @Test func readOnlyRunsInTheBackground() {
        #expect(policy.start(.readOnly, frontmostBundleID: "com.other", copyBundleID: copy, sessionUsable: true)
            == .run)
    }

    @Test func inputRunsOnlyWhileTheCopyIsFrontmost() {
        #expect(policy.start(.needsInput, frontmostBundleID: copy, copyBundleID: copy, sessionUsable: true) == .run)
        let queued = policy.start(.needsInput, frontmostBundleID: "com.other", copyBundleID: copy, sessionUsable: true)
        guard case let .queue(reason) = queued else {
            Issue.record("expected queue, got \(queued)")
            return
        }
        #expect(reason.hasPrefix(CheckOutcome.waitingForFocus))
        #expect(reason.contains("com.other"))
        #expect(policy.start(.needsInput, frontmostBundleID: nil, copyBundleID: copy, sessionUsable: true)
            != .run)
    }

    @Test func queueWaitsThenStops() {
        #expect(policy.next(frontmostBundleID: copy, copyBundleID: copy, sessionUsable: true, waited: .seconds(90))
            == .runNext)
        #expect(policy.next(
            frontmostBundleID: "com.other",
            copyBundleID: copy,
            sessionUsable: true,
            waited: .seconds(55)
        ) == .wait)
        let stop = policy.next(
            frontmostBundleID: "com.other",
            copyBundleID: copy,
            sessionUsable: true,
            waited: .seconds(60)
        )
        guard case let .stop(reason) = stop else {
            Issue.record("expected stop, got \(stop)")
            return
        }
        #expect(reason.hasPrefix(CheckOutcome.waitingForFocus))
    }

    @Test func queuedLinesAreCountedAndExitTwo() {
        var summary = RunSummary()
        summary.record(ResultLine(id: "A", title: "T", outcome: .pass("ok"), screenshotPath: nil))
        #expect(summary.counts == "PASS 1, FAIL 0, PERSON 0, NOT RUN 0")
        summary.record(ResultLine(id: "C", title: "T", outcome: .queued("waiting for focus: x"), screenshotPath: nil))
        #expect(summary.counts == "PASS 1, FAIL 0, PERSON 0, NOT RUN 0, QUEUED 1")
        #expect(summary.exitStatus == .aborted)
        #expect(CheckOutcome.queued("x").status == "QUEUED")
        #expect(!CheckOutcome.queued("x").isFailure)
    }

    @Test func resultsListTheQueuedChecks() {
        var summary = RunSummary()
        summary.record(ResultLine(id: "C", title: "T", outcome: .queued("waiting for focus: x"), screenshotPath: nil))
        let text = ResultsMarkdown.render(summary, header: [], screenshots: [:])
        #expect(text.contains(ResultsMarkdown.queuedHeading))
        #expect(text.contains("**C** T: QUEUED, waiting for focus: x"))
        let empty = ResultsMarkdown.render(RunSummary(), header: [], screenshots: [:])
        #expect(!empty.contains(ResultsMarkdown.queuedHeading))
    }
}
