import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// While the cursor blinks, a small overlay view draws it and a blink only changes the overlay's opacity (brief T17
/// round B4, TE-PERF-05). What the screen shows must still equal a full redraw with the cursor in the "on" half and
/// without it in the "off" half, pixel for pixel.
@MainActor
struct TerminalCursorOverlayTests {
    static let columns = 16
    static let rows = 5
    /// Vietnamese with stacked marks above and below in the rows around the cursor, wide CJK, a coloured background.
    static let screen = "Tiếng Việt: Ẫ Ự\r\n\u{1B}[44mặ ữ 中文 ab\u{1B}[0m\r\nTiếng Việt: Ổ Ệ\r\nxyz"
    /// Cursor positions (1-based CSI H row;column): first column, on a wide head, mid-row on a stacked letter, the
    /// last column.
    nonisolated static let positions = ["2;1", "2;5", "3;14", "3;16"]

    private static func host(scale: CGFloat) throws -> CursorOverlayHost {
        let host = try CursorOverlayHost(columns: columns, rows: rows, scale: scale)
        host.feed(screen)
        return host
    }

    @Test(arguments: RenderTestSupport.scales, positions)
    func onAndOffHalvesEqualAFullRedraw(scale: CGFloat, position: String) throws {
        let host = try Self.host(scale: scale)
        defer { host.close() }
        host.feed("\u{1B}[\(position)H")
        #expect(host.isOverlayShown, "on half")
        #expect(host.view.contentCursor == nil, "the content never draws a blinking cursor")
        #expect(try host.drawScreen().differingPixelCount(from: host.fullRedraw(cursor: host.blockCursor())) == 0)
        host.view.blinkTimerDidFire()
        #expect(!host.isOverlayShown, "off half")
        #expect(try host.drawScreen().differingPixelCount(from: host.fullRedraw(cursor: nil)) == 0)
    }

    @Test func overlayCoversTheCursorCellsAndOneColumnEachSide() throws {
        let host = try Self.host(scale: 2)
        defer { host.close() }
        let metrics = host.view.renderer.metrics
        func cells(_ row: Int, _ column: Int, _ span: Int) -> CGRect {
            CGRect(
                x: CGFloat(column) * metrics.cellWidth, y: CGFloat(row) * metrics.cellHeight,
                width: CGFloat(span) * metrics.cellWidth, height: metrics.cellHeight
            )
        }
        host.feed("\u{1B}[2;5H") // on 中 (columns 4-5, 0-based)
        #expect(host.overlay.frame == cells(1, 3, 4))
        host.feed("\u{1B}[1;1H")
        #expect(host.overlay.frame == cells(0, 0, 2), "clamped at the first column")
        host.feed("\u{1B}[3;16H")
        #expect(host.overlay.frame == cells(2, 14, 2), "clamped at the last column")
    }

    @Test func blinkChangesOnlyTheOverlayOpacity() throws {
        let host = try Self.host(scale: 2)
        defer { host.close() }
        _ = try host.drawContent() // brings the backing store up to date
        #expect(host.view.backing.isClean)
        let invalidated = host.view.lastInvalidatedRects
        let redraws = host.overlay.redrawRequests
        for half in 1 ... 4 {
            host.view.blinkTimerDidFire()
            #expect(host.overlay.alphaValue == (half.isMultiple(of: 2) ? 1 : 0))
            #expect(!host.overlay.isHidden)
            #expect(host.view.backing.isClean, "no row of the grid is drawn again")
            #expect(host.view.lastInvalidatedRects == invalidated, "nothing of the grid is invalidated")
            #expect(host.overlay.redrawRequests == redraws, "the overlay is not drawn again")
        }
    }

    @Test func outputMovesAndRedrawsTheOverlayAndShowsTheCursor() throws {
        let host = try Self.host(scale: 1)
        defer { host.close() }
        let before = host.overlay.frame
        #expect(before.width > 0, "placed by the first frame")
        host.view.blinkTimerDidFire()
        #expect(!host.isOverlayShown)
        var redraws = host.overlay.redrawRequests
        host.feed("ab")
        #expect(host.isOverlayShown, "output restarts the on half")
        #expect(host.overlay.frame.minX == before.minX + 2 * host.view.renderer.metrics.cellWidth)
        #expect(host.overlay.redrawRequests > redraws)
        #expect(try host.drawScreen().differingPixelCount(from: host.fullRedraw(cursor: host.blockCursor())) == 0)
        // A change under the overlay that does not move the cursor (DECSC, write left of it, DECRC) redraws it too.
        let frame = host.overlay.frame
        redraws = host.overlay.redrawRequests
        host.feed("\u{1B}7\u{1B}[4;5H\u{1B}[41mQ\u{1B}[0m\u{1B}8")
        #expect(host.overlay.frame == frame)
        #expect(host.overlay.redrawRequests > redraws)
        #expect(try host.drawScreen().differingPixelCount(from: host.fullRedraw(cursor: host.blockCursor())) == 0)
    }

    enum SteadyCase: CaseIterable, Sendable {
        case steadyStyle, reduceMotion, windowNotKey
    }

    @Test(arguments: SteadyCase.allCases)
    func aCursorThatDoesNotBlinkIsDrawnByTheContent(steady: SteadyCase) throws {
        let host = try CursorOverlayHost(
            columns: Self.columns, rows: Self.rows, scale: 2, reduceMotion: steady == .reduceMotion
        )
        defer { host.close() }
        host.feed(Self.screen)
        switch steady {
        case .steadyStyle:
            host.feed("\u{1B}[\(RenderTestSupport.steadyBlock) q")
        case .reduceMotion:
            break
        case .windowNotKey:
            host.setWindowKey(false)
        }
        #expect(host.overlay.isHidden)
        #expect(host.view.contentCursor != nil)
        #expect(host.view.contentCursor == host.view.drawnCursor)
        let cursor = TerminalCursorDrawState(
            position: host.view.cursor, shape: .block, isHollow: steady == .windowNotKey
        )
        #expect(try host.drawScreen().differingPixelCount(from: host.fullRedraw(cursor: cursor)) == 0)
    }

    @Test func blinkStartsAgainWhenTheWindowBecomesKey() throws {
        let host = try Self.host(scale: 2)
        defer { host.close() }
        host.setWindowKey(false)
        #expect(host.overlay.isHidden)
        host.setWindowKey(true)
        #expect(host.isOverlayShown)
        #expect(try host.drawScreen().differingPixelCount(from: host.fullRedraw(cursor: host.blockCursor())) == 0)
    }

    @Test func hiddenCursorAndScrolledUpViewHideTheOverlay() throws {
        let host = try Self.host(scale: 1)
        defer { host.close() }
        host.feed("\u{1B}[?25l")
        #expect(host.overlay.isHidden, "DECTCEM off")
        host.feed("\u{1B}[?25h")
        #expect(host.isOverlayShown)
        host.feed(String(repeating: "\r\nline", count: Self.rows * 2))
        host.view.scrollViewport(by: Self.rows)
        #expect(host.view.overlayCursor == nil, "the cursor is below the view")
        #expect(host.overlay.isHidden)
        host.view.scrollViewportToBottom()
        #expect(host.isOverlayShown)
    }

    /// AppKit hands the overlay the grid's whole invalidated rect as its dirty rect on a scroll (brief KX-06): the
    /// overlay draws its own cells only, not the grid under that rect.
    @Test func aDirtyRectLargerThanTheOverlayDrawsOnlyTheOverlay() throws {
        let host = try Self.host(scale: 2)
        defer { host.close() }
        let overlay = host.overlay
        let frame = overlay.frame
        var drawn: [CGRect] = []
        overlay.drawContent = { rect, _ in drawn.append(rect) }
        let context = try #require(CGContext(
            data: nil, width: Int(host.view.bounds.width), height: Int(host.view.bounds.height), bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        overlay.draw(host.view.bounds.offsetBy(dx: -frame.minX, dy: -frame.minY)) // the grid's bounds
        overlay.draw(CGRect(x: frame.width * 2, y: 0, width: frame.width, height: frame.height)) // beside it
        NSGraphicsContext.restoreGraphicsState()
        #expect(drawn == [frame], "the overlay's own rect, once; nothing for a rect outside it")
    }

    @Test func theOverlayNeverTakesEvents() throws {
        let host = try Self.host(scale: 1)
        defer { host.close() }
        let frame = host.overlay.frame
        #expect(host.overlay.hitTest(CGPoint(x: frame.midX, y: frame.midY)) == nil)
        #expect(host.view.hitTest(CGPoint(x: frame.midX, y: frame.midY)) === host.view)
        #expect(!host.overlay.isAccessibilityElement())
    }
}
