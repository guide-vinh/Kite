import Foundation
import LiveCheckCore
import Testing

/// Brief HARNESS3: screenshots only while the copy is frontmost, and rows that start without remembered terminal tabs.
struct HarnessThreeTests {
    let identity = CopyIdentity()

    func decide(_ frontmost: String?, onScreen: Bool = true) -> CaptureDecision {
        CaptureGuard.decide(frontmostBundleID: frontmost, copyBundleID: identity.bundleID, windowIsOnScreen: onScreen)
    }

    // MARK: Frontmost guard

    @Test func capturesOnlyTheFrontmostCopysOnScreenWindow() {
        #expect(decide(identity.bundleID) == .capture)
    }

    @Test func anotherAppInFrontSkipsTheShot() {
        #expect(decide("com.example.chat") == .skip("screenshot skipped: frontmost is com.example.chat, not the copy"))
        #expect(decide(identity.protectedBundleID) != .capture)
    }

    @Test func noFrontmostReadingSkipsTheShot() {
        #expect(decide(nil) == .skip("screenshot skipped: frontmost is no frontmost app, not the copy"))
    }

    @Test func aWindowOffScreenSkipsTheShotEvenWithTheCopyInFront() {
        #expect(decide(identity.bundleID, onScreen: false)
            == .skip("screenshot skipped: the copy's window is not on screen"))
    }

    @Test func aStaleCopyReadingNextToAnotherAppSkips() {
        let combined = FrontmostResolution.combined(
            [identity.bundleID, "com.example.chat", identity.bundleID], copyBundleID: identity.bundleID
        )
        #expect(decide(combined) != .capture)
    }

    @Test func everySkipReasonCarriesThePrefix() {
        for decision in [decide(nil), decide("com.example.chat"), decide(identity.bundleID, onScreen: false)] {
            guard case let .skip(reason) = decision else {
                Issue.record("expected a skip")
                continue
            }
            #expect(reason.hasPrefix(CaptureGuard.skippedPrefix))
        }
    }

    // MARK: Row start cleanup

    @Test func deletesTheRememberedTabsFromTheCopysDomainOnly() throws {
        let arguments = try RowStartCleanup.deleteArguments(domain: identity.bundleID, identity: identity)
        #expect(arguments == [["delete", "com.kite.app.agentcheck", "terminal.openTabs"]])
    }

    @Test func refusesTheUsersDomainAndOthers() {
        #expect(throws: CleanupPathError.self) {
            try RowStartCleanup.deleteArguments(domain: identity.protectedBundleID, identity: identity)
        }
        #expect(throws: CleanupPathError.self) {
            try RowStartCleanup.deleteArguments(domain: "com.example.other", identity: identity)
        }
        #expect(throws: CleanupPathError.self) {
            try RowStartCleanup.deleteArguments(domain: identity.bundleID + ".extra", identity: identity)
        }
    }

    @Test func aStoredRecordIsALeftover() {
        let dirty = TerminalPrefs(values: ["terminal.openTabs": "[{\"project\":\"in-sync\"}]", "terminal.engine": "1"])
        #expect(RowStartCleanup.leftovers(in: dirty) == ["terminal.openTabs"])
        let clean = TerminalPrefs(values: ["terminal.engine": "1"])
        #expect(RowStartCleanup.leftovers(in: clean).isEmpty)
    }

    @Test func leftoversAreReadFromTheExportedDomain() throws {
        let plist: [String: Any] = ["terminal.openTabs": Data("[]".utf8), "terminal.restoresTabs": Data("true".utf8)]
        let exported = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        #expect(RowStartCleanup.leftovers(in: TerminalPrefs(exported: exported)) == ["terminal.openTabs"])
        #expect(RowStartCleanup.leftovers(in: TerminalPrefs(exported: Data())).isEmpty)
    }

    @Test func theRestoreSettingItselfIsKept() {
        #expect(!RowStartCleanup.keys.contains("terminal.restoresTabs"))
    }
}
