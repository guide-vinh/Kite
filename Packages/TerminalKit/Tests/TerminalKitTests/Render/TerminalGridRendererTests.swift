import CoreGraphics
import TerminalCore
@testable import TerminalKit
import Testing

/// Glyphs, styles and decorations probed in offscreen renders (TE-REN-01/07/11).
@MainActor
struct TerminalGridRendererTests {
    private static let columns = 6

    private static func render(_ text: String, scale: CGFloat = 2) throws -> (OffscreenCanvas, TerminalGridRenderer) {
        let renderer = try RenderTestSupport.renderer(scale: scale)
        let rows = RenderTestSupport.renderRows(text, columns: columns, rows: 1)
        return try (RenderTestSupport.draw(rows, columns: columns, renderer: renderer), renderer)
    }

    @Test func hiddenDrawsNoGlyphAndNoDecoration() throws {
        let (canvas, renderer) = try Self.render("\u{1B}[8;4;9;53mMM")
        let rect = renderer.cellRect(row: 0, column: 0, span: 2)
        #expect(canvas.isFilled(rect, with: renderer.colors.palette.background))
    }

    @Test func inverseFillsTheCellWithTheForeground() throws {
        let (canvas, renderer) = try Self.render("\u{1B}[7m ")
        #expect(canvas.isFilled(renderer.cellRect(row: 0, column: 0), with: renderer.colors.palette.foreground))
        #expect(canvas.isFilled(renderer.cellRect(row: 0, column: 1), with: renderer.colors.palette.background))
    }

    @Test func backgroundColourFillsExactlyItsCells() throws {
        let (canvas, renderer) = try Self.render("a\u{1B}[48;5;196m  \u{1B}[0m")
        let red = TerminalRGB(red: 255, green: 0, blue: 0)
        #expect(canvas.isFilled(renderer.cellRect(row: 0, column: 1, span: 2), with: red))
        #expect(canvas.isFilled(renderer.cellRect(row: 0, column: 3), with: renderer.colors.palette.background))
    }

    @Test func wideCharacterIsCentredOverTwoCells() throws {
        let (canvas, renderer) = try Self.render("中")
        let background = renderer.colors.palette.background
        let ink = canvas.inkPixels(in: renderer.cellRect(row: 0, column: 0, span: 2), background: background)
        let minX = try #require(ink.map(\.x).min()), maxX = try #require(ink.map(\.x).max())
        let pixelWidth = Int((2 * renderer.metrics.cellWidth * canvas.scale).rounded())
        let leftGap = minX, rightGap = pixelWidth - 1 - maxX
        #expect(abs(leftGap - rightGap) <= Int(canvas.scale) + 1, "left \(leftGap) right \(rightGap)")
        #expect(canvas.isFilled(renderer.cellRect(row: 0, column: 2), with: background))
    }

    @Test func boldUsesTheBoldFaceNotABrighterColour() throws {
        let (regular, renderer) = try Self.render("M")
        let (bold, _) = try Self.render("\u{1B}[1mM")
        let rect = renderer.cellRect(row: 0, column: 0)
        let background = renderer.colors.palette.background
        let regularInk = regular.inkPixels(in: rect, background: background).count
        let boldInk = bold.inkPixels(in: rect, background: background)
        #expect(boldInk.count > regularInk)
        let solid = boldInk.map { bold.pixel(x: $0.x, y: $0.y) }
        #expect(solid.contains(renderer.colors.palette.foreground))
    }

    @Test func nfdClusterDrawsTheMarksAboveTheBase() throws {
        let (nfd, renderer) = try Self.render("A\u{0302}\u{0303}")
        let (base, _) = try Self.render("A")
        let rect = renderer.cellRect(row: 0, column: 0)
        let background = renderer.colors.palette.background
        let nfdTop = try #require(nfd.inkPixels(in: rect, background: background).map(\.y).min())
        let baseTop = try #require(base.inkPixels(in: rect, background: background).map(\.y).min())
        #expect(nfdTop < baseTop)
    }

    /// Brief KE-C item 1: a skin-toned emoji and a flag are each shaped as one glyph run over their 2 cells, and
    /// nothing is drawn after them.
    @Test func skinToneAndFlagDrawAsOneRunEach() throws {
        let (canvas, renderer) = try Self.render("\u{1F44D}\u{1F3FD}\u{1F1FB}\u{1F1F3}")
        #expect(renderer.glyphs.cachedClusterCount(face: .regular) == 2)
        let background = renderer.colors.palette.background
        #expect(!canvas.inkPixels(in: renderer.cellRect(row: 0, column: 0, span: 2), background: background).isEmpty)
        #expect(!canvas.inkPixels(in: renderer.cellRect(row: 0, column: 2, span: 2), background: background).isEmpty)
        #expect(canvas.isFilled(renderer.cellRect(row: 0, column: 4, span: 2), with: background))
    }

    /// Regression: drawing a cluster moved the text origin, so the glyphs after it landed off their cells.
    @Test func glyphsAfterAClusterStayInTheirCells() throws {
        let (afterCluster, renderer) = try Self.render("e\u{0302}\u{0301} MM")
        let (plain, _) = try Self.render("e MM")
        let background = renderer.colors.palette.background
        for column in 2 ... 3 {
            let rect = renderer.cellRect(row: 0, column: column)
            let expected = plain.inkPixels(in: rect, background: background).map { "\($0.x),\($0.y)" }
            #expect(!expected.isEmpty)
            #expect(afterCluster.inkPixels(in: rect, background: background).map { "\($0.x),\($0.y)" } == expected)
        }
    }

    @Test func underlineStrikeAndOverlineDrawLines() throws {
        let (canvas, renderer) = try Self.render("\u{1B}[4m \u{1B}[0;9m \u{1B}[0;53m ")
        let metrics = renderer.metrics
        let foreground = renderer.colors.palette.foreground
        func lineAt(column: Int, top: CGFloat) -> Bool {
            let cell = renderer.cellRect(row: 0, column: column)
            let line = CGRect(x: cell.minX, y: top, width: cell.width, height: metrics.lineThickness)
            return canvas.isFilled(line, with: foreground)
        }
        #expect(lineAt(column: 0, top: metrics.underlineTop))
        #expect(lineAt(column: 1, top: metrics.strikethroughTop))
        #expect(lineAt(column: 2, top: 0))
        #expect(!lineAt(column: 0, top: 0))
    }

    @Test func sgr58ColoursTheUnderline() throws {
        let (canvas, renderer) = try Self.render("\u{1B}[4;58;5;196m ")
        let cell = renderer.cellRect(row: 0, column: 0)
        let line = CGRect(
            x: cell.minX, y: renderer.metrics.underlineTop, width: cell.width, height: renderer.metrics.lineThickness
        )
        #expect(canvas.isFilled(line, with: TerminalRGB(red: 255, green: 0, blue: 0)))
    }
}
