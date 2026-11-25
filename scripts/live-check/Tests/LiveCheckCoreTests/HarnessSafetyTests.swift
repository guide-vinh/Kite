import Foundation
import LiveCheckCore
import Testing

/// Brief LC2-p5: Sparkle off in the copy, the network assert, caffeinate, the lock pause and the focus wait.
@Suite("Harness safety (LC2-p5)")
struct HarnessSafetyTests {
    let copy = CopyIdentity()

    @Test func updaterDefaultsTurnKiteAndSparkleOffInTheCopyDomainOnly() {
        let entries = CopyUpdaterSettings.defaultsEntries
        #expect(entries.map(\.key) == [
            "updates.checksAutomatically",
            "SUEnableAutomaticChecks",
            "SUAutomaticallyUpdate",
        ])
        let domain = copy.bundleID
        #expect(entries[0].writeArguments(domain: domain) == [
            "write", domain, "updates.checksAutomatically", "-data", "66616c7365",
        ])
        #expect(entries[1].writeArguments(domain: domain) == [
            "write",
            domain,
            "SUEnableAutomaticChecks",
            "-bool",
            "false",
        ])
        #expect(entries[2].writeArguments(domain: domain) == [
            "write",
            domain,
            "SUAutomaticallyUpdate",
            "-bool",
            "false",
        ])
        #expect(domain != copy.protectedBundleID)
        #expect(CopyUpdaterSettings.infoPlistValues == [
            "SUEnableAutomaticChecks": false,
            "SUAutomaticallyUpdate": false,
        ])
    }

    @Test func renameKeepsTheFeedAndTheKeyAndTurnsSparkleOff() throws {
        let source: [String: Any] = [
            "CFBundleIdentifier": "com.kite.app", "CFBundleExecutable": "Kite",
            "SUFeedURL": "https://example.invalid/a",
            "SUPublicEDKey": "abc=", "SUEnableAutomaticChecks": true,
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: source, format: .binary, options: 0)
        let renamed = try InfoPlistRename(identity: copy).rename(data)
        let plist = try #require(
            PropertyListSerialization.propertyList(from: renamed.data, options: [], format: nil) as? [String: Any]
        )
        #expect(V1UpdaterPlist(infoDictionary: plist).hasUpdater)
        let reading = UpdaterOffReading(plist: plist, defaults: nil)
        #expect(reading.isOff)
        #expect(reading.plistLines == [
            "Info.plist SUEnableAutomaticChecks = NO",
            "Info.plist SUAutomaticallyUpdate = NO",
        ])
    }

    @Test func readBackNeedsEveryKeyOffInPlistAndDomain() throws {
        let plist: [String: Any] = ["SUEnableAutomaticChecks": false, "SUAutomaticallyUpdate": false]
        let domain: [String: Any] = [
            "SUEnableAutomaticChecks": false, "SUAutomaticallyUpdate": 0,
            "updates.checksAutomatically": Data("false".utf8),
        ]
        let off = UpdaterOffReading(plist: plist, defaults: domain)
        #expect(off.isOff)
        #expect(off.defaultsLines.last == "defaults updates.checksAutomatically = json false")
        var kiteOn = domain
        kiteOn["updates.checksAutomatically"] = Data("true".utf8)
        #expect(!UpdaterOffReading(plist: plist, defaults: kiteOn).isOff)
        var sparkleOn = domain
        sparkleOn["SUEnableAutomaticChecks"] = true
        #expect(!UpdaterOffReading(plist: plist, defaults: sparkleOn).isOff)
        #expect(!UpdaterOffReading(plist: plist, defaults: [:]).isOff)
        #expect(!UpdaterOffReading(plist: [:], defaults: domain).isOff)
        let exported = try PropertyListSerialization.data(fromPropertyList: domain, format: .xml, options: 0)
        let parsed = UpdaterOffReading.domain(from: exported)
        #expect(parsed != nil)
        #expect(UpdaterOffReading(plist: plist, defaults: parsed ?? [:]).isOff)
        #expect(UpdaterOffReading.domain(from: Data("not a plist".utf8)) == nil)
    }

    @Test func anySocketIsAViolationNamingTheRemote() {
        let socket = NetworkSocket(proto: "TCP", local: "10.0.0.2:50000", remote: "198.51.100.1:443", state: "SYN_SENT")
        let violation = NetworkAssert.violation(.sockets([socket]))
        #expect(violation == "network used by the copy's process tree: TCP 198.51.100.1:443 (SYN_SENT)")
        #expect(NetworkAssert.violation(.sockets([])) == nil)
        #expect(NetworkAssert.violation(.unreadable("lsof exit 2")) == nil)
    }

    @Test func caffeinateHoldsSleepOffForTheHarnessPID() {
        #expect(SleepAssertion.tool == "caffeinate")
        #expect(SleepAssertion.arguments(harnessPID: 4242) == ["-dimsu", "-w", "4242"])
    }

    @Test func lockPausePollsAndGivesUpOnlyAtTheLimit() {
        let policy = LockPausePolicy()
        #expect(policy.poll == .seconds(30) && policy.limit == .seconds(7200))
        #expect(policy.decide(sessionUsable: true, elapsed: .seconds(9000)) == .proceed)
        #expect(policy.decide(sessionUsable: false, elapsed: .zero) == .wait)
        #expect(policy.decide(sessionUsable: false, elapsed: .seconds(7199)) == .wait)
        guard case let .giveUp(reason) = policy.decide(sessionUsable: false, elapsed: .seconds(7200)) else {
            Issue.record("expected giveUp")
            return
        }
        #expect(reason.hasPrefix(SessionLockState.lockedReason))
        let line = ResultLine(id: "P", title: "p", outcome: .notRun(reason), screenshotPath: nil)
        #expect(RunSummary.isAbortingNotRun(line))
    }

    @Test func focusWaitPollsFiveSecondsForTenMinutesAndYieldsToALock() {
        let policy = FocusWaitPolicy()
        #expect(policy.poll == .seconds(5) && policy.limit == .seconds(600))
        func decide(_ front: String?, usable: Bool = true, _ seconds: Int) -> FocusWaitPolicy.Decision {
            policy.decide(
                frontmostBundleID: front,
                copyBundleID: copy.bundleID,
                sessionUsable: usable,
                elapsed: .seconds(seconds)
            )
        }
        #expect(decide(copy.bundleID, 0) == .proceed)
        #expect(decide("com.kite.app", 599) == .wait)
        #expect(decide(copy.bundleID, usable: false, 0) == .locked)
        guard case let .giveUp(reason) = decide("com.kite.app", 600) else {
            Issue.record("expected giveUp")
            return
        }
        #expect(reason.hasPrefix(FocusRegainPolicy.notFrontmostReason) && reason.contains("com.kite.app"))
        #expect(decide(nil, 600) == .giveUp(policy.giveUpReason(frontmostBundleID: nil)))
    }

    @Test func interruptedChecksResumeTwiceThenAreNotRunWithTheirPrefix() {
        #expect(Limits.maxCheckResumes == 2)
        #expect(CheckInterruption.mayResume(after: 0) && CheckInterruption.mayResume(after: 1))
        #expect(!CheckInterruption.mayResume(after: 2))
        let locked = CheckInterruption.screenLocked.exhaustedReason(resumes: 2)
        let focus = CheckInterruption.focusLost("frontmost is com.kite.app").exhaustedReason(resumes: 2)
        #expect(locked.hasPrefix(SessionLockState.lockedReason))
        #expect(focus.hasPrefix(FocusRegainPolicy.notFrontmostReason) && focus.contains("com.kite.app"))
    }

    @Test func helpTextNamesTheSafetyRules() {
        for text in ["caffeinate -dimsu", "4 the copy's process tree opened an internet socket", "at most 10 min",
                     "at most 2 h", "SUEnableAutomaticChecks"]
        {
            #expect(HelpText.usage.contains(text), "\(text)")
        }
    }
}
