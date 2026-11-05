import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// A scroll shifts the view's drawn pixels and draws only a few rows again (brief T17 round B2); what the view shows
/// must still equal a full redraw of the same state, pixel for pixel (ADR 0031 D6).
@MainActor
struct TerminalScrollShiftPixelTests {
    static let columns = 14
    static let rows = 6

    /// Three marks stacked below one letter: their ink reaches into the row below.
    static let stackedBelow = "a\u{0323}\u{0324}\u{0325}"

    /// Line `index`: stacked marks above (Ẫ, NFC and NFD) and below (ặ, ự, `stackedBelow`), wide CJK, a coloured
    /// background.
    static func line(_ index: Int) -> String {
        let marks = index.isMultiple(of: 2) ? "ẪặỰ" : "ẪặỰ".decomposedStringWithCanonicalMapping
        return "\u{1B}[4\(index % 7 + 1)m\(marks)\u{1B}[0m 中文 ữ\(stackedBelow)\(index)"
    }

    static func fill(_ host: ScrollShiftHost) {
        host.feed((0 ..< rows).map(line).joined(separator: "\r\n"))
    }

    @Test(arguments: RenderTestSupport.scales)
    func eachShiftedFrameEqualsAFullRedraw(scale: CGFloat) throws {
        let host = try ScrollShiftHost(columns: Self.columns, rows: Self.rows, scale: scale)
        Self.fill(host)
        #expect(try host.presentAndCompare() == 0)
        for index in Self.rows ..< Self.rows + 8 {
            host.feed("\r\n" + Self.line(index))
            #expect(try host.presentAndCompare() == 0, "line \(index) @\(scale)x")
            #expect(host.view.lastRedrawnRows.count < Self.rows, "line \(index) was not a shift")
        }
    }

    /// AppKit copies only the invalidated rects; between scrolls a one-row edit is copied alone.
    @Test(arguments: RenderTestSupport.scales)
    func partialCopiesBetweenShiftsStayExact(scale: CGFloat) throws {
        let host = try ScrollShiftHost(columns: Self.columns, rows: Self.rows, scale: scale)
        Self.fill(host)
        host.present()
        for index in Self.rows ..< Self.rows + 4 {
            host.feed("\r\n" + Self.line(index))
            host.present(host.view.lastInvalidatedRects.reduce(CGRect.null) { $0.union($1) })
            host.feed("\u{1B}7\u{1B}[2;3HỮ\u{1B}8")
            #expect(!host.view.lastInvalidatedRects.contains(host.view.bounds))
            host.present(host.view.lastInvalidatedRects.reduce(CGRect.null) { $0.union($1) })
            #expect(try host.canvas.differingPixelCount(from: host.fullRedraw()) == 0, "line \(index) @\(scale)x")
        }
    }

    /// The cursor's pixels move with the text: the old cursor row is drawn again where it went, the new one too; the
    /// IME marked text at the cursor likewise.
    @Test(arguments: RenderTestSupport.scales)
    func cursorAndMarkedTextAfterAShift(scale: CGFloat) throws {
        let host = try ScrollShiftHost(columns: Self.columns, rows: Self.rows, scale: scale)
        Self.fill(host)
        host.present()
        host.feed("\r\n" + Self.line(10) + "\u{1B}[3;4H")
        #expect(try host.presentAndCompare() == 0)
        #expect(host.view.lastRedrawnRows.count < Self.rows)
        host.view.setMarkedText("ữ", selectedRange: NSRange(location: 1, length: 0), replacementRange: .notFound)
        #expect(try host.presentAndCompare() == 0)
        host.feed("\u{1B}[\(Self.rows);1H\r\n" + Self.line(11))
        #expect(try host.presentAndCompare() == 0, "@\(scale)x")
        #expect(host.view.lastRedrawnRows.count < Self.rows)
    }

    /// A selection across the top rows survives a scroll (its lines did not change) and moves with them.
    @Test(arguments: RenderTestSupport.scales)
    func selectionCrossingTheShiftBoundary(scale: CGFloat) throws {
        let host = try ScrollShiftHost(columns: Self.columns, rows: Self.rows, scale: scale)
        Self.fill(host)
        let reader = host.engine.reader()
        let first = reader.screenFirstLine
        var selection = TerminalSelection.begin(
            at: TerminalTextPosition(line: first, column: 2), granularity: .character, rectangular: false, in: reader
        )
        selection.extend(to: TerminalTextPosition(line: first + 2, column: 5), in: reader)
        host.view.selection = selection
        host.view.invalidate([host.view.bounds])
        #expect(try host.presentAndCompare() == 0)
        host.feed("\r\n" + Self.line(20))
        #expect(host.view.selection != nil, "the scroll did not touch the selected lines")
        #expect(try host.presentAndCompare() == 0, "@\(scale)x")
        #expect(host.view.lastRedrawnRows.count < Self.rows)
    }

    /// DECSTBM: a region scroll marks only the region's rows; the rows outside keep their pixels.
    @Test(arguments: RenderTestSupport.scales)
    func scrollRegionRedrawsOnlyTheRegion(scale: CGFloat) throws {
        let host = try ScrollShiftHost(columns: Self.columns, rows: Self.rows, scale: scale)
        Self.fill(host)
        host.feed("\u{1B}[2;4r\u{1B}[4;1H") // rows 2–4 (indices 1–3), cursor on the region's bottom row
        host.present()
        host.feed("\r\n" + Self.line(30) + "\r\n" + Self.line(31))
        let neighbours = TerminalRenderLayout.neighbourRows
        #expect(try host.presentAndCompare() == 0, "@\(scale)x")
        let drawn = host.view.lastRedrawnRows
        #expect(!drawn.isEmpty && drawn.allSatisfy { (1 - neighbours ... 3 + neighbours).contains($0) })
    }

    /// Several scrolls between two frames shift once by their sum; the result equals scrolling frame by frame.
    @Test(arguments: RenderTestSupport.scales)
    func threeCoalescedScrollsEqualThreeSingleScrolls(scale: CGFloat) throws {
        let coalesced = try ScrollShiftHost(columns: Self.columns, rows: Self.rows, scale: scale)
        let single = try ScrollShiftHost(columns: Self.columns, rows: Self.rows, scale: scale)
        for host in [coalesced, single] {
            Self.fill(host)
            host.present()
        }
        coalesced.feed((40 ..< 43).map { "\r\n" + Self.line($0) }.joined())
        coalesced.present()
        #expect(coalesced.view.lastRedrawnRows.count < Self.rows)
        for index in 40 ..< 43 {
            single.feed("\r\n" + Self.line(index))
            single.present()
        }
        #expect(coalesced.canvas.differingPixelCount(from: single.canvas) == 0)
        #expect(try coalesced.canvas.differingPixelCount(from: coalesced.fullRedraw()) == 0, "@\(scale)x")
    }

    /// Frames held by synchronized output (mode 2026) are published as one shift when the program ends the update.
    @Test func synchronizedOutputPublishesTheHeldScrollsAsOneShift() throws {
        let host = try ScrollShiftHost(columns: Self.columns, rows: Self.rows, scale: 2)
        Self.fill(host)
        host.present()
        host.feed("\u{1B}[?2026h\r\n" + Self.line(50) + "\r\n" + Self.line(51))
        host.present()
        host.feed("\u{1B}[?2026l")
        #expect(try host.presentAndCompare() == 0)
        #expect(host.view.lastRedrawnRows.count < Self.rows)
    }

    /// Scrolled up into the scrollback (T11), output that scrolls the screen leaves the view's top line and its
    /// pixels where they were: no shift, the view's rows are read again.
    @Test func scrollingWhileScrolledUpKeepsTheViewport() throws {
        let host = try ScrollShiftHost(columns: Self.columns, rows: Self.rows, scale: 2)
        Self.fill(host)
        host.feed((60 ..< 66).map { "\r\n" + Self.line($0) }.joined())
        host.view.scrollViewport(by: 3)
        #expect(!host.view.viewport.isAtBottom)
        #expect(try host.presentAndCompare() == 0)
        let top = host.view.viewport.topLine
        host.feed("\r\n" + Self.line(70))
        #expect(host.view.viewport.topLine == top)
        #expect(try host.presentAndCompare() == 0)
    }

    /// A theme change after shifts redraws every row.
    @Test func themeChangeRedrawsEverything() throws {
        let host = try ScrollShiftHost(columns: Self.columns, rows: Self.rows, scale: 2)
        Self.fill(host)
        host.present()
        host.feed("\r\n" + Self.line(80))
        host.present()
        try host.view.apply(theme: KiteSkyTheme.theme(.dark))
        #expect(try host.presentAndCompare() == 0)
        #expect(host.view.lastRedrawnRows == IndexSet(integersIn: 0 ..< Self.rows))
    }
}

private extension NSRange {
    static let notFound = NSRange(location: NSNotFound, length: 0)
}
