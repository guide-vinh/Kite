import Foundation
import LiveCheckCore
import Testing

/// LC8: the project window's Accessibility gap. AX errors are named in dumps, the enhanced-UI request is read back
/// and logged, and `ax-smoke` parses, decides focus and tallies its launches.
struct AccessibilityGapTests {
    let parser = CommandLineParser(catalog: CheckCatalog())

    // MARK: AXErrorText

    @Test func namesTheErrorsThatMeanNoAnswer() {
        #expect(AXErrorText.name(-25204) == "cannotComplete (-25204)")
        #expect(AXErrorText.name(-25202) == "invalidUIElement (-25202)")
        #expect(AXErrorText.name(-25211) == "apiDisabled (-25211)")
        #expect(AXErrorText.name(0) == "success")
        #expect(AXErrorText.name(-1) == "AXError -1")
    }

    @Test func aChildrenReadIsNotedOnlyWhenItGaveNoAnswer() {
        #expect(AXErrorText.childrenNote(code: 0) == nil, "empty children: the element answered")
        #expect(AXErrorText.childrenNote(code: -25212) == nil, "noValue: a leaf")
        #expect(AXErrorText.childrenNote(code: -25205) == nil, "attributeUnsupported: a leaf")
        #expect(AXErrorText.childrenNote(code: -25204) == "children=cannotComplete (-25204)")
        #expect(AXErrorText.childrenNote(code: -25200) == "children=failure (-25200)")
    }

    // MARK: EnhancedUIReading

    @Test func theReadBackDecidesWhetherTheTreeWasAskedFor() {
        let taken = EnhancedUIReading(pid: 42, setCode: -25208, readCode: 0, readBack: true)
        #expect(taken.isOn, "AppKit answers notImplemented and still takes the value")
        #expect(taken.logLine == "accessibility: AXEnhancedUserInterface on pid 42: set notImplemented (-25208), "
            + "read back true (on)")
        let refused = EnhancedUIReading(pid: 42, setCode: 0, readCode: 0, readBack: false)
        #expect(!refused.isOn)
        #expect(refused.logLine.hasSuffix("read back false (NOT on: SwiftUI may expose no tree to the checks)"))
        let unanswered = EnhancedUIReading(pid: 42, setCode: -25204, readCode: -25204, readBack: nil)
        #expect(!unanswered.isOn)
        #expect(unanswered.logLine.contains("read back cannotComplete (-25204)"))
    }

    // MARK: ax-smoke

    @Test func parsesAXSmoke() throws {
        let command = try parser.parse(["ax-smoke", "--app", "/a/Kite.app", "--owner", "lc8", "--launches", "3"])
        #expect(command == ParsedCommand(subcommand: .axSmoke, app: "/a/Kite.app", owner: "lc8", launches: 3))
        let byDefault = try parser.parse(["ax-smoke", "--app", "/a/Kite.app", "--owner", "lc8"])
        #expect(byDefault.launches == Limits.axSmokeLaunches)
    }

    @Test(arguments: ["0", "-1", "21", "five", ""])
    func refusesALaunchCountOutOfBounds(value: String) {
        #expect(throws: UsageError.self) {
            try parser.parse(["ax-smoke", "--app", "a", "--owner", "o", "--launches", value])
        }
    }

    @Test func axSmokeNeedsAppAndOwnerAndTakesNoInputOptions() {
        #expect(throws: UsageError.missingOption("--owner", .axSmoke)) { try parser.parse(["ax-smoke", "--app", "a"]) }
        #expect(throws: UsageError.unknownOption("--open", .axSmoke)) {
            try parser.parse(["ax-smoke", "--app", "a", "--owner", "o", "--open", "in-sync"])
        }
        #expect(throws: UsageError.unknownOption("--launches", .run)) {
            try parser.parse(["run", "--app", "a", "--lock-owner", "o", "--launches", "2"])
        }
    }

    @Test func aVisibleButInactiveCopyKeepsFocusUntouched() {
        let copy = "com.kite.app.agentcheck"
        #expect(ExploreFocusCheck.focusProblem(
            frontmostBefore: "com.example.editor", frontmostNow: "com.example.editor", copyIsActive: false,
            copyBundleID: copy
        ) == nil)
        #expect(ExploreFocusCheck.focusProblem(
            frontmostBefore: "com.example.editor", frontmostNow: copy, copyIsActive: false, copyBundleID: copy
        ) == "the copy became active")
        #expect(ExploreFocusCheck.focusProblem(
            frontmostBefore: "com.example.editor", frontmostNow: "com.example.mail", copyIsActive: false,
            copyBundleID: copy
        ) == "frontmost changed from com.example.editor to com.example.mail")
    }

    @Test func everyLaunchMustSeeTheRail() {
        let seen = launch(1, railSeen: true)
        let missed = launch(2, railSeen: false)
        #expect(AXSmokeTally(launches: [seen, seen]).exitStatus == .success)
        #expect(AXSmokeTally(launches: [seen, missed]).exitStatus == .checkFailed)
        #expect(AXSmokeTally(launches: []).exitStatus == .checkFailed, "no launch proves nothing")
        #expect(AXSmokeTally(launches: [seen, missed]).summary
            == "ax-smoke: rail seen through the slot host in 1 of 2 fresh launches")
    }

    @Test func aLaunchLineNamesTheHostsAnswer() {
        #expect(launch(1, railSeen: true).line == "PASS | launch 1 | pid 7 | enhanced UI on | window seen | slot host "
            + "seen, children 3 (success) | rail through the host seen after 120 ms")
        let unanswered = AXSmokeLaunch(
            index: 2, pid: 8, enhancedUIOn: false, windowSeen: true, hostSeen: true, hostChildrenCode: -25204,
            hostChildren: 0, railSeen: false, elapsedMilliseconds: 15000
        )
        #expect(unanswered.line.hasPrefix("FAIL | launch 2"))
        #expect(unanswered.line.contains("enhanced UI off"))
        #expect(unanswered.line.contains("children 0 (cannotComplete (-25204))"))
    }

    private func launch(_ index: Int, railSeen: Bool) -> AXSmokeLaunch {
        AXSmokeLaunch(
            index: index, pid: 7, enhancedUIOn: true, windowSeen: true, hostSeen: true, hostChildrenCode: 0,
            hostChildren: 3, railSeen: railSeen, elapsedMilliseconds: 120
        )
    }
}
