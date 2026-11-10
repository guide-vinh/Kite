import CoreGraphics
import TerminalCore
@testable import TerminalKit
import Testing

/// Kite's renderer paints the technical line symbols U+23B8–U+23BF as paths at cell size (TE-REN-03, step 43): fonts
/// draw Claude Code's `⎿` as a small, low "L".
@MainActor
struct TerminalTechnicalSymbolTests {
    nonisolated static let scalars: [Unicode.Scalar] = TerminalBoxLayout.technicalScalars
        .compactMap(Unicode.Scalar.init)
    /// SGR parameters of the four faces: regular, bold, italic, bold italic.
    nonisolated static let faceSGRs = ["0", "1", "3", "1;3"]
    private static let columns = 3

    @Test func tableCoversEveryTechnicalLineSymbol() {
        #expect(Self.scalars.count == 0x23C0 - 0x23B8)
        for scalar in Self.scalars {
            guard case let .rules(rules) = TerminalBoxDrawingTable.shape(for: scalar) else {
                Issue.record("U+\(String(scalar.value, radix: 16)) has no rules")
                continue
            }
            #expect(!rules.isEmpty)
        }
        #expect(TerminalBoxDrawingTable.shape(for: "\u{23B7}") == nil)
        #expect(TerminalBoxDrawingTable.shape(for: "\u{23C0}") == nil)
    }

    /// Every symbol draws ink in its own cell and none outside it, and never asks the font for a glyph.
    @Test(arguments: RenderTestSupport.scales)
    func everySymbolDrawsInsideItsCellWithoutTheFont(scale: CGFloat) throws {
        let renderer = try RenderTestSupport.renderer(scale: scale)
        let background = renderer.colors.palette.background
        for scalar in Self.scalars {
            let rows = RenderTestSupport.renderRows("\r\n \(Character(scalar))", columns: Self.columns, rows: 3)
            let canvas = try RenderTestSupport.draw(rows, columns: Self.columns, renderer: renderer)
            let cell = renderer.cellRect(row: 1, column: 1)
            let inside = canvas.inkPixels(in: cell, background: background).count
            let all = canvas.inkPixels(
                in: CGRect(origin: .zero, size: CGSize(
                    width: CGFloat(Self.columns) * renderer.metrics.cellWidth,
                    height: CGFloat(rows.count) * renderer.metrics.cellHeight
                )),
                background: background
            ).count
            #expect(inside > 0, "U+\(String(scalar.value, radix: 16)) drew nothing")
            #expect(all == inside, "U+\(String(scalar.value, radix: 16)) drew outside its cell")
        }
        #expect(renderer.glyphs.cachedGlyphCount == 0)
    }

    /// `⎿` covers at least the rows `└` covers in the same face (tolerance 0: both are whole-pixel rects on the same
    /// cell axes), and spans the cell from its top to its bottom.
    @Test(arguments: RenderTestSupport.scales, faceSGRs)
    func cornerSpansTheCellLikeBoxDrawing(scale: CGFloat, sgr: String) throws {
        let renderer = try RenderTestSupport.renderer(scale: scale)
        let background = renderer.colors.palette.background
        let rows = RenderTestSupport.renderRows("\u{1B}[\(sgr)m\u{2514} \u{23BF}", columns: Self.columns, rows: 1)
        let canvas = try RenderTestSupport.draw(rows, columns: Self.columns, renderer: renderer)
        let box = try #require(Self.inkRows(canvas, renderer.cellRect(row: 0, column: 0), background))
        let corner = try #require(Self.inkRows(canvas, renderer.cellRect(row: 0, column: 2), background))
        #expect(corner.lowerBound <= box.lowerBound, "⎿ \(corner) vs └ \(box)")
        #expect(corner.upperBound >= box.upperBound, "⎿ \(corner) vs └ \(box)")
        #expect(corner == 0 ... canvas.pixelHeight - 1)
    }

    /// `⎿`'s stem lies on the column of `│`'s, so a `⎿` under a `│` joins it.
    @Test(arguments: RenderTestSupport.scales)
    func cornerStemJoinsAVerticalLineAbove(scale: CGFloat) throws {
        let renderer = try RenderTestSupport.renderer(scale: scale)
        let background = renderer.colors.palette.background
        let rows = RenderTestSupport.renderRows("\u{2502}\r\n\u{23BF}", columns: 1, rows: 2)
        let canvas = try RenderTestSupport.draw(rows, columns: 1, renderer: renderer)
        let line = Self.inkColumns(canvas, renderer.cellRect(row: 0, column: 0), background)
        let stem = Self.inkColumns(canvas, renderer.cellRect(row: 1, column: 0).insetBy(dx: 0, dy: 1), background)
        #expect(!line.isEmpty)
        #expect(line.isSubset(of: stem), "│ columns \(line.sorted()) vs ⎿ columns \(stem.sorted())")
    }

    private static func inkRows(
        _ canvas: OffscreenCanvas, _ rect: CGRect, _ background: TerminalRGB
    ) -> ClosedRange<Int>? {
        let ys = canvas.inkPixels(in: rect, background: background).map(\.y)
        guard let low = ys.min(), let high = ys.max() else {
            return nil
        }
        return low ... high
    }

    /// Columns inked in every pixel row of `rect` (the stem), not those of the arm only.
    private static func inkColumns(_ canvas: OffscreenCanvas, _ rect: CGRect, _ background: TerminalRGB) -> Set<Int> {
        let ink = canvas.inkPixels(in: rect, background: background)
        let rowCount = Set(ink.map(\.y)).count
        let perColumn = Dictionary(grouping: ink, by: \.x).mapValues(\.count)
        return Set(perColumn.filter { $0.value == rowCount }.keys)
    }
}
