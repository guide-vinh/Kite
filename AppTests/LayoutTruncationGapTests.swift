import AppKit
import Testing

/// RV1-P7 rule 1 (RV1-P6 seed 1b), on synthetic elements: a line-count hypothesis holds only when the label wraps at
/// the frame's width into exactly that many lines in the hypothesis's font.
@MainActor
struct LayoutTruncationGapTests {
    private typealias Fixture = LayoutChecksTests

    static let title = "Chưa mở tệp nào"

    /// RV1-P6 seed 1b: the empty-state title clipped to 119×24 at Extra Large. Its height is also "two lines of
    /// 10–11.5 pt", fonts that hold it on one line: those hypotheses no longer explain the frame, so it is truncated,
    /// measured in the one-line font its height implies (19.5–21 pt).
    @Test func aOneLineLabelIsNotTwoLinesOfASmallFont() throws {
        let frame = CGRect(x: 863.5, y: 323.5, width: 119, height: 24)
        let twoLines = SwiftUITextMetrics().hypotheses(height: frame.height).filter { $0.lines == 2 }
        #expect(!twoLines.isEmpty)
        let wrapWidth = frame.width + LayoutAuditLimits.textFitTolerance
        #expect(twoLines.allSatisfy {
            SwiftUITextMetrics.lineCount(of: Self.title, font: $0.font, width: wrapWidth) == 1
        })
        let findings = LayoutChecks.truncations([Fixture.element(1, label: Self.title, frame: frame)])
        let finding = try #require(findings.first)
        #expect(findings.count == 1)
        #expect(finding.limit == Double(frame.width))
        #expect(finding.measured > Double(frame.width) * 1.2)
    }

    /// A Settings-style footnote that wraps onto two lines of 11 pt in a frame two lines tall still fits.
    @Test func aRealTwoLineFootnoteStillFits() {
        let font = NSFont.systemFont(ofSize: 11)
        let label = "Kite mở lại các thẻ terminal khi bạn mở lại dự án này"
        let width = (SwiftUITextMetrics.measure(label, font: font, width: nil).width * 0.6).rounded()
        let wrapWidth = width + LayoutAuditLimits.textFitTolerance
        #expect(SwiftUITextMetrics.lineCount(of: label, font: font, width: wrapWidth) == 2)
        let height = Double(SwiftUITextMetrics.measure(label, font: font, width: wrapWidth).height)
        let frame = CGRect(x: 0, y: 0, width: width, height: height)
        #expect(LayoutChecks.truncations([Fixture.element(1, label: label, frame: frame)]).isEmpty)
    }

    @Test func lineCountCountsWrappedLines() {
        let font = NSFont.systemFont(ofSize: Fixture.bodySize)
        let label = Fixture.label
        let width = Double(SwiftUITextMetrics.measure(label, font: font, width: nil).width)
        #expect(SwiftUITextMetrics.lineCount(of: label, font: font, width: width + 1) == 1)
        #expect(SwiftUITextMetrics.lineCount(of: label, font: font, width: (width * 0.6).rounded()) == 2)
    }
}
