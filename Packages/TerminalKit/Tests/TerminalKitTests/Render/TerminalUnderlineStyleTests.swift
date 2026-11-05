import CoreGraphics
import TerminalCore
@testable import TerminalKit
import Testing

/// The five underline styles draw five different shapes, in the SGR 58 colour, inside the row (TE-REN-11).
@MainActor
struct TerminalUnderlineStyleTests {
    /// SGR `4:n` sub-parameters: single, double, curly, dotted, dashed.
    static let styles = [1, 2, 3, 4, 5]
    /// Cells per style, so dotted and dashed repeat.
    static let cellsPerStyle = 3
    static let red = TerminalRGB(red: 255, green: 0, blue: 0)
    static let curlyIndex = 2
    /// Largest channel difference allowed for an anti-aliased pixel of the curly underline.
    static let antialiasTolerance = 32

    /// The largest channel difference between two colours.
    static func distance(_ lhs: TerminalRGB, _ rhs: TerminalRGB) -> Int {
        max(
            abs(Int(lhs.red) - Int(rhs.red)), abs(Int(lhs.green) - Int(rhs.green)), abs(Int(lhs.blue) - Int(rhs.blue))
        )
    }

    /// One run of `cellsPerStyle` spaces per style, each underlined in SGR 58 colour 196 (pure red).
    private static func render(scale: CGFloat) throws -> (OffscreenCanvas, TerminalGridRenderer) {
        let renderer = try RenderTestSupport.renderer(scale: scale)
        let spaces = String(repeating: " ", count: cellsPerStyle)
        let text = styles.map { "\u{1B}[4:\($0);58;5;196m\(spaces)" }.joined()
        let columns = styles.count * cellsPerStyle
        let rows = RenderTestSupport.renderRows(text, columns: columns, rows: 1)
        return try (RenderTestSupport.draw(rows, columns: columns, renderer: renderer), renderer)
    }

    @Test(arguments: RenderTestSupport.scales)
    func stylesDifferAndUseTheUnderlineColour(scale: CGFloat) throws {
        let (canvas, renderer) = try Self.render(scale: scale)
        let background = renderer.colors.palette.background
        var shapes: [Set<String>] = []
        for index in Self.styles.indices {
            let rect = renderer.cellRect(row: 0, column: index * Self.cellsPerStyle, span: Self.cellsPerStyle)
            let ink = canvas.inkPixels(in: rect, background: background)
            let origin = Int((rect.minX * scale).rounded())
            // The most strongly inked pixel is the SGR 58 colour (exactly, or nearly for the anti-aliased curve).
            let strongest = ink.map { canvas.pixel(x: $0.x, y: $0.y) }.max {
                Self.distance($0, background) < Self.distance($1, background)
            }
            let tolerance = index == Self.curlyIndex ? Self.antialiasTolerance : 0
            #expect(try Self.distance(#require(strongest), Self.red) <= tolerance, "style \(Self.styles[index])")
            // Anti-aliased curly pixels are blends of red and the background, never the foreground.
            #expect(ink.allSatisfy { canvas.pixel(x: $0.x, y: $0.y) != renderer.colors.palette.foreground })
            shapes.append(Set(ink.map { "\($0.x - origin),\($0.y)" }))
        }
        #expect(Set(shapes).count == Self.styles.count, "two underline styles drew the same pixels")
    }

    @Test(arguments: RenderTestSupport.scales)
    func doubleHasTwoLinesAndDottedAndDashedHaveGaps(scale: CGFloat) throws {
        let (canvas, renderer) = try Self.render(scale: scale)
        let background = renderer.colors.palette.background
        func ink(style index: Int) -> [(x: Int, y: Int)] {
            let rect = renderer.cellRect(row: 0, column: index * Self.cellsPerStyle, span: Self.cellsPerStyle)
            return canvas.inkPixels(in: rect, background: background)
        }
        let line = Int((renderer.metrics.lineThickness * scale).rounded())
        let doubleRows = Set(ink(style: 1).map(\.y))
        #expect(doubleRows.count == 2 * line)
        #expect(doubleRows.max().map { $0 - doubleRows.min()! + 1 } == 3 * line, "one line thickness of gap")
        let runWidth = Int((CGFloat(Self.cellsPerStyle) * renderer.metrics.cellWidth * scale).rounded())
        for style in [3, 4] {
            let columns = Set(ink(style: style).map(\.x))
            #expect(columns.count < runWidth, "style \(Self.styles[style]) has no gaps")
            #expect(columns.count > runWidth / 3)
        }
        #expect(Set(ink(style: 0).map(\.x)).count == runWidth, "single is solid")
    }

    @Test(arguments: RenderTestSupport.scales)
    func everyStyleStaysInsideTheRow(scale: CGFloat) throws {
        let renderer = try RenderTestSupport.renderer(scale: scale)
        let columns = Self.styles.count
        let text = "\r\n" + Self.styles.map { "\u{1B}[4:\($0);58;2;0;128;255m " }.joined()
        let canvas = try RenderTestSupport.draw(
            RenderTestSupport.renderRows(text, columns: columns, rows: 3), columns: columns, renderer: renderer
        )
        let background = renderer.colors.palette.background
        #expect(canvas.inkPixels(in: renderer.rowRect(0, columns: columns), background: background).isEmpty)
        #expect(canvas.inkPixels(in: renderer.rowRect(2, columns: columns), background: background).isEmpty)
        let truecolor = TerminalRGB(red: 0, green: 128, blue: 255)
        let row = canvas.inkPixels(in: renderer.rowRect(1, columns: columns), background: background)
        #expect(row.contains { canvas.pixel(x: $0.x, y: $0.y) == truecolor })
    }
}
