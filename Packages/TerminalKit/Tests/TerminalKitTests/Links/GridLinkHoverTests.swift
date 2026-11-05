import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// ⌘-hover on the real view (brief T12 B test 1): over an OSC 8 link or a detected URL with ⌘ held the link's cells
/// are in the overlay, the cursor rects and the tooltip; without ⌘ nothing; releasing ⌘ removes it; it works in the
/// scrollback viewport; only the link's rows are redrawn.
@MainActor
struct GridLinkHoverTests {
    private static func harness() throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.feed(LinkTestContent.line)
        return harness
    }

    private static func columns(_ ranges: [Range<TerminalTextPosition>]) -> [Range<Int>] {
        ranges.map { $0.lowerBound.column ..< $0.upperBound.column }
    }

    @Test func commandHoverOverOSC8LinkUnderlinesItAndShowsTheTarget() throws {
        let harness = try Self.harness()
        try LinkTestContent.move(harness, column: 1.5, row: 0.5, command: true)
        let view = harness.view
        let target = try #require(view.linkHover.target)
        #expect(target.uri == LinkTestContent.osc8URI)
        #expect(target.source == .osc8)
        #expect(Self.columns(target.cellRanges) == [LinkTestContent.osc8Columns])
        #expect(view.overlayDrawState?.link == target.cellRanges)
        #expect(view.toolTip == LinkTestContent.osc8URI)
        let metrics = view.renderer.metrics
        #expect(view.linkCursorRects == [CGRect(
            x: 0, y: 0, width: CGFloat(LinkTestContent.osc8Columns.count) * metrics.cellWidth,
            height: metrics.cellHeight
        )])
    }

    @Test func commandHoverOverDetectedURLUnderlinesIt() throws {
        let harness = try Self.harness()
        try LinkTestContent.move(harness, column: 20.5, row: 0.5, command: true)
        let target = try #require(harness.view.linkHover.target)
        #expect(target.uri == LinkTestContent.detectedURI)
        #expect(target.source == .detected)
        #expect(Self.columns(target.cellRanges) == [LinkTestContent.detectedColumns])
        #expect(harness.view.toolTip == LinkTestContent.detectedURI)
    }

    @Test func hoverWithoutCommandShowsNothing() throws {
        let harness = try Self.harness()
        try LinkTestContent.move(harness, column: 1.5, row: 0.5, command: false)
        #expect(harness.view.linkHover.target == nil)
        #expect(harness.view.overlayDrawState == nil)
        #expect(harness.view.toolTip == nil)
        #expect(harness.view.linkCursorRects.isEmpty)
    }

    @Test func pressingAndReleasingCommandTogglesTheHover() throws {
        let harness = try Self.harness()
        try LinkTestContent.move(harness, column: 20.5, row: 0.5, command: false)
        #expect(harness.view.linkHover.target == nil)
        try LinkTestContent.flags(harness, command: true)
        #expect(harness.view.linkHover.target?.uri == LinkTestContent.detectedURI)
        try LinkTestContent.flags(harness, command: false)
        #expect(harness.view.linkHover.target == nil)
        #expect(harness.view.toolTip == nil)
        #expect(harness.view.overlayDrawState == nil)
    }

    @Test func movingOffTheLinkClearsIt() throws {
        let harness = try Self.harness()
        try LinkTestContent.move(harness, column: 1.5, row: 0.5, command: true)
        #expect(harness.view.linkHover.target != nil)
        try LinkTestContent.move(harness, column: 8.5, row: 0.5, command: true)
        #expect(harness.view.linkHover.target == nil)
        try LinkTestContent.move(harness, column: 1.5, row: 3.5, command: true)
        #expect(harness.view.linkHover.target == nil)
    }

    @Test func onlyTheLinkRowsAreRedrawn() throws {
        let harness = try GridMouseHarness()
        harness.feed("first line\r\n\r\n" + LinkTestContent.line)
        try LinkTestContent.move(harness, column: 1.5, row: 2.5, command: true)
        #expect(harness.view.linkHover.target != nil)
        #expect(harness.view.lastInvalidatedRects == harness.view.rowRects(IndexSet(integer: 2)))
        try LinkTestContent.flags(harness, command: false)
        #expect(harness.view.lastInvalidatedRects == harness.view.rowRects(IndexSet(integer: 2)))
    }

    @Test func hoverWorksInTheScrollbackViewport() throws {
        let harness = try Self.harness()
        harness.feedLines(40)
        let view = harness.view
        view.scrollViewport(by: 30)
        #expect(!view.viewport.isAtBottom)
        // The link line is absolute line 0; find the view row that shows it.
        let row = 0 - view.viewport.topLine
        try #require(row >= 0 && row < view.drawnRows.count)
        try LinkTestContent.move(harness, column: 20.5, row: Double(row) + 0.5, command: true)
        let target = try #require(view.linkHover.target)
        #expect(target.uri == LinkTestContent.detectedURI)
        #expect(target.cellRanges.first?.lowerBound.line == 0)
        #expect(view.linkCursorRects.first?.minY == CGFloat(row) * view.renderer.metrics.cellHeight)
    }

    @Test func scrollingUpdatesTheHover() throws {
        let harness = try Self.harness()
        harness.feedLines(40)
        let view = harness.view
        view.scrollViewport(by: 30)
        let row = 0 - view.viewport.topLine
        try LinkTestContent.move(harness, column: 1.5, row: Double(row) + 0.5, command: true)
        #expect(view.linkHover.target?.uri == LinkTestContent.osc8URI)
        view.scrollViewport(by: -1)
        // The pointer now sits over the line below the link.
        #expect(view.linkHover.target == nil)
    }

    @Test func longTargetsAreCutInTheTooltip() {
        let long = "https://example.com/" + String(repeating: "a", count: 500)
        let tip = TerminalGridView.linkToolTip(for: long)
        #expect(tip.count == TerminalKitLimits.maxLinkToolTipLength + TerminalKitLimits.linkToolTipEllipsis.count)
        #expect(tip.hasPrefix("https://example.com/aaa"))
        #expect(tip.hasSuffix(TerminalKitLimits.linkToolTipEllipsis))
        #expect(TerminalGridView.linkToolTip(for: "https://a.b") == "https://a.b")
    }
}
