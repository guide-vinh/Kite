import CoreKit
import Foundation
@testable import Kite
import Testing

/// UX2 Low items of the terminal strip and its popups: the banner's grey "×" (UX2-13) and the failure mark of a failed
/// Command History row (UX2-09).
@MainActor
struct TerminalStripLowFixesTests {
    @Test func theBannersDismissGlyphIsGreyNotTheAccent() {
        #expect(BannerView.dismissGlyphColor == .secondaryLabel)
    }

    @Test func onlyAFailedCommandShowsTheFailureMark() {
        func entry(_ status: Int32?) -> CommandHistoryEntry {
            CommandHistoryEntry(
                command: "make",
                lastRunAt: Date(timeIntervalSinceReferenceDate: 0),
                lastExitStatus: status,
                runCount: 1
            )
        }
        #expect(CommandHistoryRowView.failedStatus(of: entry(2)) == 2)
        #expect(CommandHistoryRowView.failedStatus(of: entry(-1)) == -1)
        #expect(CommandHistoryRowView.failedStatus(of: entry(0)) == nil)
        #expect(CommandHistoryRowView.failedStatus(of: entry(nil)) == nil)
    }
}
