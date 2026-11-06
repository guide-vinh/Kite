@testable import TerminalCore
import Testing

/// Brief T18 fix round 1, item 2 (SEC-01): trimming unbalanced closers is linear in the URL. Counted steps, no
/// timing.
struct URLDetectorWorkTests {
    /// A 40-column screen: the detection window holds `maxLinkDetectionRows` rows of it.
    private static let columns = 40

    /// A URL followed by a whole detection window of `)`: every closer is unbalanced and is dropped.
    @Test func trimmingAWindowOfClosersIsLinear() {
        let closers = TerminalLimits.maxLinkDetectionRows * Self.columns
        let cells = LinkInput.textCells("http://a" + String(repeating: ")", count: closers))
        var steps = 0
        let urls = TerminalURLDetector.urls(in: cells, steps: &steps)
        #expect(urls.map(\.uri) == ["http://a"])
        #expect(steps <= 2 * cells.count)
    }

    /// Balanced closers are kept and the steps stay linear when most of the body is brackets (a URL that still fits
    /// `maxHyperlinkURIBytes`).
    @Test func balancedClosersAreKeptInLinearSteps() {
        let pairs = TerminalLimits.maxHyperlinkURIBytes / 4
        let body = String(repeating: "(", count: pairs) + String(repeating: ")", count: pairs)
        let cells = LinkInput.textCells("http://a/" + body + "))).")
        var steps = 0
        let urls = TerminalURLDetector.urls(in: cells, steps: &steps)
        #expect(urls.map(\.uri) == ["http://a/" + body])
        #expect(steps <= 2 * cells.count)
    }
}
