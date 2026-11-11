import Foundation
import LiveCheckCore
import Testing

@Suite("V1.updater and run preconditions")
struct V1UpdaterTests {
    @Test func feedWithoutKeyIsInert() {
        let plist = V1UpdaterPlist(infoDictionary: [
            "SUFeedURL": "https://example.invalid/appcast.xml",
            "SUPublicEDKey": " ",
        ])
        #expect(plist.isInert)
        #expect(plist.summary == "SUFeedURL present, SUPublicEDKey absent or empty")
        #expect(!plist.summary.contains("example"))
        #expect(V1UpdaterPlist(infoDictionary: ["SUFeedURL": "https://example.invalid/a.xml"]).isInert)
    }

    @Test func keyOrNoFeedIsNotTheExpectedInertState() {
        let withKey = V1UpdaterPlist(feedURL: "https://example.invalid/a.xml", publicKey: "abc=")
        #expect(!withKey.isInert && withKey.hasPublicKey)
        #expect(!V1UpdaterPlist(infoDictionary: [:]).isInert)
        #expect(!V1UpdaterPlist(feedURL: 3, publicKey: nil).hasFeedURL)
    }

    @Test func inertHintMustShowWithoutTheRunningHint() {
        #expect(V1UpdaterLabels.showsInertHint(["Updates", V1UpdaterLabels.unavailableHint]))
        #expect(!V1UpdaterLabels.showsInertHint(["Updates"]))
        #expect(!V1UpdaterLabels.showsInertHint([V1UpdaterLabels.unavailableHint, V1UpdaterLabels.availableHint]))
    }

    @Test func sessionMustBeUnlockedAndOnConsole() {
        let unlocked = SessionLockState(dictionary: ["kCGSSessionOnConsoleKey": true])
        #expect(unlocked.isUsable)
        let locked = SessionLockState(dictionary: ["kCGSSessionOnConsoleKey": true, "CGSSessionScreenIsLocked": 1])
        #expect(!locked.isUsable && locked.isScreenLocked)
        #expect(!SessionLockState(dictionary: ["kCGSSessionOnConsoleKey": false]).isUsable)
        #expect(!SessionLockState(dictionary: nil).isUsable)
        #expect(SessionLockState.lockedReason == "screen locked: live run needs an unlocked session")
    }

    @Test func notRunForFocusOrLockExitsTwo() {
        func summary(_ outcome: CheckOutcome) -> RunSummary {
            var summary = RunSummary()
            summary.record(ResultLine(id: "A", title: "a", outcome: .pass("ok"), screenshotPath: nil))
            summary.record(ResultLine(id: "B", title: "b", outcome: outcome, screenshotPath: nil))
            return summary
        }
        #expect(summary(.notRun(FocusRegainPolicy.notFrontmostReason + "; network: none")).exitStatus == .aborted)
        #expect(summary(.notRun(SessionLockState.lockedReason)).exitStatus == .aborted)
        #expect(summary(.notRun("the copy is not running")).exitStatus == .success)
        #expect(summary(.needsPerson("copy not frontmost")).exitStatus == .success)
        #expect(summary(.fail("x")).exitStatus == .checkFailed)
    }
}
