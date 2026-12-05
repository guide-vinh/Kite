import LiveCheckCore
import Testing

/// The TERMTAB checks' catalog entries, typed commands and PID reading (`TT.*`).
struct TermTabTests {
    static let ids = ["TT.move", "TT.restore", "TT.modes", "TT.fullscreen", "TT.maxrestore", "TT.fsrestore"]
    static let withManualParts = ["TT.move", "TT.modes"]

    @Test func catalogHasBothChecksAutomated() throws {
        let catalog = CheckCatalog()
        for id in Self.ids {
            let check = try #require(catalog.check(id: id))
            #expect(check.requirement == .automated)
            #expect(check.expected.contains("in-sync") && check.expected.contains("⌃⌘T"))
        }
        #expect(Timing.termTabLoopWait < Timing.checkTimeout, "the loop ends well inside one run")
    }

    @Test func pidLinesParseAndTheTypedCommandDoesNot() {
        let text = """
        ~/in-sync % printf 'TTPID-%s\\n' $$
        TTPID-4242
        ~/in-sync % printf 'TTPID-%s\\n' $$
          TTPID-4242  
        TTPID-12x
        """
        #expect(TermTabReading.pids(in: text) == [4242, 4242])
        #expect(TermTabReading.pids(in: "no marker here").isEmpty)
    }

    /// live0110 TT.restore: the new prompt under the "Restored" line, or none (only the cursor) after it.
    @Test func thePromptAfterTheRestoreMarkerIsRead() {
        let good = "user@host in-sync %\nRestored Dec 4, 2026 at 8:26 AM\nuser@host in-sync % \n\n"
        #expect(TermTabReading.promptAfterRestoreMarker(in: good) == .below)
        let bare = "user@host in-sync %\nRestored Dec 4, 2026 at 8:26 AM\n   \n\n"
        #expect(TermTabReading.promptAfterRestoreMarker(in: bare) == .missing)
        #expect(TermTabReading.promptAfterRestoreMarker(in: "user@host in-sync % ") == nil)
    }

    @Test func commandsPrintTheMarkers() {
        #expect(TermTabReading.pidCommand == "printf 'TTPID-%s\\n' $$")
        let loop = TermTabReading.loopCommand(count: Limits.termTabLoopLines, pause: Timing.termTabLoopPauseArgument)
        #expect(loop == "for i in $(seq 1 600); do printf 'TTB-%04d\\n' \"$i\"; sleep 0.02; done")
        #expect(L2ScrollView(text: "TTB-0001\nTTB-0600", prefix: TermTabLabels.loopPrefix).shownNumbers == [1, 600])
    }

    @Test func theMoveHappensWhileTheLoopStillPrints() {
        #expect(Limits.termTabMoveAfterLine < Limits.termTabLoopLines / 2)
        #expect(Limits.termTabRestoreTabs >= 2)
    }
}
