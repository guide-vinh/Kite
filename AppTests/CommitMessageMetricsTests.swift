import Foundation
@testable import Kite
import Testing

/// The summary, the 50/72 tiers and where the body starts.
struct CommitMessageMetricsTests {
    private func text(_ length: Int) -> String {
        String(repeating: "x", count: length)
    }

    @Test func theSummaryIsTheFirstLine() {
        let metrics = CommitMessageMetrics(message: "First\nSecond\n\nBody")
        #expect(metrics.summary == "First")
        #expect(metrics.length == 5)
        #expect(metrics.summaryRange == NSRange(location: 0, length: 5))
    }

    @Test(arguments: [
        (0, CommitMessageMetrics.Tier.within), (50, .within), (51, .long), (72, .long), (73, .tooLong), (200, .tooLong),
    ])
    func theTierFollowsTheLength(length: Int, tier: CommitMessageMetrics.Tier) {
        let metrics = CommitMessageMetrics(message: text(length) + "\n\n" + text(100))
        #expect(metrics.length == length)
        #expect(metrics.tier == tier)
        #expect(metrics.hasDottedUnderline == (tier == .tooLong))
    }

    /// UX2-26: only the characters past 72 are underlined, counted as a person counts them (UTF-16 range for AppKit).
    @Test func onlyTheOverflowIsUnderlined() {
        #expect(CommitMessageMetrics(message: text(72)).overflowRange == nil)
        #expect(CommitMessageMetrics(message: text(80) + "\n\nBody").overflowRange == NSRange(location: 72, length: 8))
        let emoji = String(repeating: "🪁", count: 73)
        #expect(CommitMessageMetrics(message: emoji).overflowRange == NSRange(location: 144, length: 2))
    }

    @Test func charactersAreCountedAsAPersonCountsThem() {
        #expect(CommitMessageMetrics(message: "Sửa lỗi 🪁").length == 9)
        #expect(CommitMessageMetrics(message: "e\u{301}").length == 1)
    }

    @Test(arguments: ["", "   ", "\n\nBody", "\t\nBody"])
    func aBlankFirstLineIsAnEmptySummary(message: String) {
        #expect(CommitMessageMetrics(message: message).isSummaryEmpty)
    }

    @Test func aSummaryWithTextIsNotEmpty() {
        #expect(!CommitMessageMetrics(message: " x").isSummaryEmpty)
    }

    @Test(arguments: [
        ("One line", nil as Int?),
        ("Two\nlines", nil),
        ("Summary\n", nil),
        ("Summary\n\n", nil),
        ("Summary\n\nBody", 9),
        ("Summary\ncontinues\n\nBody\n\nMore", 19),
        ("Summary\n  \nBody", 11),
        ("\n\nBody", 2),
        ("🪁\n\nBody", 4),
    ])
    func theBodyStartsAfterTheFirstBlankLine(message: String, start: Int?) {
        #expect(CommitMessageMetrics(message: message).bodyStart == start)
    }
}
