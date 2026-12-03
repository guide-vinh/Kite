import AppKit
@testable import TerminalKit
import Testing

/// Engine: SwiftTerm. Claude Code's `⎿` (U+23BF) is drawn at cell height (step 43): its ink covers at least the pixel
/// rows SwiftTerm's own `└` (U+2514, painted from the cell top to the centre) covers in the same face.
///
/// Tolerance: 1 device pixel. `└` is painted with anti-aliasing off on whole pixels; `⎿` is a scaled font outline
/// whose top lands on the cell top in points, so anti-aliasing may leave its top pixel row empty.
///
/// Faces: a named font (Menlo, shipped with macOS) for regular, bold, italic and bold italic, because SwiftTerm keeps
/// the cascade through `NSFontManager.convert` for a named font. With the monospaced system font SwiftTerm drops the
/// cascade for bold and italic (pinned in `TerminalFontCascadeTests`), so only its regular face is checked here.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct SwiftTermTechnicalSymbolPixelTests {
    nonisolated static let namedFontName = "Menlo-Regular"
    nonisolated static let faceSGRs = ["0", "1", "3", "1;3"]
    private static let tolerancePixels = 1
    /// `└`, three blanks, `⎿`: the gap keeps a glyph's overhang out of the other's columns.
    private static let line = "\u{2514}   \u{23BF}"
    private static let cornerColumn = 4
    private static let hideCursor = "\u{1B}[?25l"

    private nonisolated static var hasNamedFont: Bool {
        NSFont(name: namedFontName, size: NSFont.systemFontSize) != nil
    }

    @Test(.enabled(if: hasNamedFont, "The host lacks Menlo"), arguments: faceSGRs)
    func cornerCoversTheBoxCornerRowsWithANamedFont(sgr: String) throws {
        try expectCornerCoversBox(fontName: Self.namedFontName, sgr: sgr)
    }

    @Test func cornerCoversTheBoxCornerRowsWithTheSystemFont() throws {
        try expectCornerCoversBox(fontName: TerminalTestSupport.missingFontName, sgr: "0")
    }

    private func expectCornerCoversBox(fontName: String, sgr: String) throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        harness.session.apply(fontName: fontName, size: TerminalTestSupport.fontSize)
        harness.feed(Self.hideCursor + "\u{1B}[\(sgr)m" + Self.line)
        let view = harness.view
        let rep = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: rep)
        let pixelsPerPoint = CGFloat(rep.pixelsWide) / view.bounds.width
        let cellWidth = TerminalCellFittedFallback.cellWidth(of: view.font) * pixelsPerPoint
        let rows = Int((2 * Self.cellHeight(of: view.font) * pixelsPerPoint).rounded(.up))
        let box = try #require(Self.inkRows(rep, columns: 0 ..< Int(2 * cellWidth), rows: rows))
        let cornerStart = Int((CGFloat(Self.cornerColumn) - 1) * cellWidth)
        let cornerEnd = Int((CGFloat(Self.cornerColumn) + 2) * cellWidth)
        let corner = try #require(Self.inkRows(rep, columns: cornerStart ..< cornerEnd, rows: rows))
        #expect(corner.lowerBound <= box.lowerBound + Self.tolerancePixels, "⎿ rows \(corner), └ rows \(box)")
        #expect(corner.upperBound >= box.upperBound - Self.tolerancePixels, "⎿ rows \(corner), └ rows \(box)")
    }

    private static func cellHeight(of font: NSFont) -> CGFloat {
        (CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font)).rounded(.up)
    }

    /// The first and last pixel row (from the top) among `rows` with a pixel in `columns` unlike the background
    /// (read at the bottom-right pixel, which no text reaches).
    private static func inkRows(_ rep: NSBitmapImageRep, columns: Range<Int>, rows: Int) -> ClosedRange<Int>? {
        let background = rep.colorAt(x: rep.pixelsWide - 1, y: rep.pixelsHigh - 1)
        var inked: [Int] = []
        for y in 0 ..< min(rows, rep.pixelsHigh) {
            let hasInk = columns.clamped(to: 0 ..< rep.pixelsWide).contains { x in
                rep.colorAt(x: x, y: y) != background
            }
            if hasInk {
                inked.append(y)
            }
        }
        guard let first = inked.first, let last = inked.last else {
            return nil
        }
        return first ... last
    }
}
