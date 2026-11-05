import AppKit
@testable import TerminalKit
import Testing

/// Screen geometry of the accessibility text (brief T15 Additions): from the view's bounds, the cell metrics and the
/// window's conversion only, at 1x and 2x, in a window at a non-zero screen origin; the same after the view released
/// its layer surfaces and after the layer was updated; `range(for:)` of a cell's centre round-trips.
@MainActor
struct GridAccessibilityGeometryTests {
    private static let origin = NSPoint(x: 321, y: 123)
    private static let content = "hello 中文 world\r\n  ab"

    private static func host(scale: CGFloat) throws -> RealCycleHost {
        let host = try RealCycleHost(columns: 20, rows: 5, scale: scale)
        host.window.setFrameOrigin(origin)
        host.feed(content)
        return host
    }

    /// The cell rect on the screen, computed independently: the window's origin plus the flipped view's row offset.
    private static func expectedRect(_ view: TerminalGridView, row: Int, columns: Range<Int>) -> NSRect {
        let metrics = view.renderer.metrics
        let windowOrigin = view.window?.frame.origin ?? .zero
        return NSRect(
            x: windowOrigin.x + CGFloat(columns.lowerBound) * metrics.cellWidth,
            y: windowOrigin.y + view.bounds.height - CGFloat(row + 1) * metrics.cellHeight,
            width: CGFloat(columns.count) * metrics.cellWidth,
            height: metrics.cellHeight
        )
    }

    private static func centre(_ rect: NSRect) -> NSPoint {
        NSPoint(x: rect.midX, y: rect.midY)
    }

    /// "中" (index 6, columns 6–7 of row 0) and "b" (index 18, column 3 of row 1).
    private static func expectCells(_ view: TerminalGridView, _ comment: Comment) {
        let wide = NSRange(location: 6, length: 1)
        #expect(view.accessibilityFrame(for: wide) == expectedRect(view, row: 0, columns: 6 ..< 8), comment)
        let narrow = NSRange(location: 18, length: 1)
        #expect(view.accessibilityFrame(for: narrow) == expectedRect(view, row: 1, columns: 3 ..< 4), comment)
        #expect(view.accessibilityRange(for: centre(expectedRect(view, row: 0, columns: 6 ..< 8))) == wide, comment)
        #expect(view.accessibilityRange(for: centre(expectedRect(view, row: 1, columns: 3 ..< 4))) == narrow, comment)
        let screenFrame = view.accessibilityFrame()
        #expect(screenFrame == NSRect(origin: origin, size: view.bounds.size), comment)
        #expect(screenFrame.contains(view.accessibilityFrame(for: NSRange(location: 0, length: 20))), comment)
    }

    @Test(arguments: RenderTestSupport.scales)
    func frameOfARangeIsItsCellsOnTheScreen(scale: CGFloat) throws {
        let host = try Self.host(scale: scale)
        defer { host.close() }
        #expect(host.view.renderer.metrics.scale == scale)
        Self.expectCells(host.view, "@\(scale)x")
        let twoRows = host.view.accessibilityFrame(for: NSRange(location: 2, length: 15))
        let expected = Self.expectedRect(host.view, row: 0, columns: 2 ..< 16)
            .union(Self.expectedRect(host.view, row: 1, columns: 0 ..< 2))
        #expect(twoRows == expected, "a range over two rows: both rows' cells")
        let beyond = Self.expectedRect(host.view, row: 1, columns: 12 ..< 13)
        #expect(
            host.view.accessibilityRange(for: Self.centre(beyond)) == NSRange(location: 19, length: 0),
            "right of the text: an empty range at the line's end"
        )
    }

    @Test(arguments: RenderTestSupport.scales)
    func theSameAfterTheLayerWasUpdatedAndAfterItsSurfacesWereReleased(scale: CGFloat) throws {
        let host = try Self.host(scale: scale)
        defer { host.close() }
        host.displayCycle()
        #expect(host.view.layerSurfaceBytes > 0)
        Self.expectCells(host.view, "layer updated @\(scale)x")
        host.view.isHidden = true
        #expect(host.view.layerSurfaceBytes == 0)
        Self.expectCells(host.view, "surfaces released @\(scale)x")
        host.view.isHidden = false
        host.displayCycle()
        Self.expectCells(host.view, "shown again @\(scale)x")
    }

    @Test func aBackgroundTabAnswersTheSame() throws {
        let host = try TabbedRealCycleHost(tabs: 2, columns: 20, rows: 5, scale: 2)
        defer { host.close() }
        host.window.setFrameOrigin(Self.origin)
        host.feed(0, Self.content)
        host.select(0)
        host.displayCycle()
        Self.expectCells(host.views[0], "selected tab")
        host.select(1)
        host.displayCycle()
        #expect(host.views[0].layerSurfaceBytes == 0)
        Self.expectCells(host.views[0], "background tab")
    }
}
