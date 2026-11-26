import Foundation
import LiveCheckCore
import Testing

@Suite("V1.updater and run preconditions")
struct V1UpdaterTests {
    @Test func feedAndKeyMeanTheUpdaterIsPresent() {
        let plist = V1UpdaterPlist(infoDictionary: [
            "SUFeedURL": "https://example.invalid/appcast.xml",
            "SUPublicEDKey": "abc=",
        ])
        #expect(plist.hasUpdater)
        #expect(plist.summary == "SUFeedURL present, SUPublicEDKey present")
        #expect(!plist.summary.contains("example") && !plist.summary.contains("abc"))
    }

    @Test func blankKeyOrNoFeedIsNoUpdater() {
        #expect(!V1UpdaterPlist(feedURL: "https://example.invalid/a.xml", publicKey: " ").hasUpdater)
        #expect(!V1UpdaterPlist(infoDictionary: [:]).hasUpdater)
        #expect(!V1UpdaterPlist(feedURL: 3, publicKey: "abc=").hasFeedURL)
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

    @Test func aNetworkViolationExitsFourAndAborts() {
        var summary = RunSummary()
        summary.record(ResultLine(id: "A", title: "a", outcome: .fail("x"), screenshotPath: nil))
        summary.stopForNetwork("network used by the copy's process tree: TCP 198.51.100.1:443")
        summary.stopForNetwork("later")
        #expect(summary.exitStatus == .networkUsed && RunExitStatus.networkUsed.rawValue == 4)
        #expect(summary.networkViolation == "network used by the copy's process tree: TCP 198.51.100.1:443")
        #expect(summary.isAborted)
        #expect(ResultsMarkdown.meaning(of: .networkUsed).contains("internet socket"))
    }
}
