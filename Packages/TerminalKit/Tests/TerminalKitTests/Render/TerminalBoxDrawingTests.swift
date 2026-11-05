import CoreGraphics
import TerminalCore
@testable import TerminalKit
import Testing

/// Box drawing and block elements are drawn from the path table, not the font (TE-REN-03).
@MainActor
struct TerminalBoxDrawingTests {
    nonisolated static let allScalars: [Unicode.Scalar] = (TerminalBoxLayout.lineScalars
        .lowerBound ... TerminalBoxLayout
        .blockScalars.upperBound).compactMap(Unicode.Scalar.init)

    @Test func tableCoversEveryScalarOfBothBlocks() {
        #expect(Self.allScalars.count == 0x2580 - 0x2500 + 0x25A0 - 0x2580)
        let missing = Self.allScalars.filter { TerminalBoxDrawingTable.shape(for: $0) == nil }
        #expect(missing.isEmpty, "no shape for \(missing.map { String(format: "U+%04X", $0.value) })")
        #expect(TerminalBoxDrawingTable.shape(for: "A") == nil)
        #expect(TerminalBoxDrawingTable.shape(for: "\u{25A0}") == nil)
    }

    @Test func tableSpotChecks() throws {
        func arms(_ scalar: Unicode.Scalar) throws -> TerminalBoxArms {
            guard case let .lines(arms, _) = try #require(TerminalBoxDrawingTable.shape(for: scalar)) else {
                throw ShapeMismatch()
            }
            return arms
        }
        #expect(try arms("┼") == TerminalBoxArms(code: "llll"))
        #expect(try arms("╋") == TerminalBoxArms(code: "hhhh"))
        #expect(try arms("╔") == TerminalBoxArms(code: ".dd."))
        #expect(try arms("╾") == TerminalBoxArms(code: ".l.h"))
        #expect(try TerminalBoxDrawingTable.shape(for: "┄") == .lines(
            #require(TerminalBoxArms(code: ".l.l")),
            dashes: 3
        ))
        #expect(TerminalBoxDrawingTable.shape(for: "╭") == .arc(.downRight))
        #expect(TerminalBoxDrawingTable.shape(for: "╳") == .diagonals(rising: true, falling: true))
        #expect(TerminalBoxDrawingTable.shape(for: "▒") == .shade(opacity: TerminalBoxLayout.mediumShadeOpacity))
        #expect(TerminalBoxDrawingTable.shape(for: "▟") == .blocks([.upperRight, .lowerLeft, .lowerRight]))
    }

    /// Every scalar draws ink in its own cell and none outside it, and never asks the font for a glyph.
    @Test(arguments: RenderTestSupport.scales)
    func everyScalarDrawsInsideItsCellWithoutTheFont(scale: CGFloat) throws {
        let renderer = try RenderTestSupport.renderer(scale: scale)
        let background = renderer.colors.palette.background
        for scalar in Self.allScalars {
            // The character in the middle of a 3 × 3 grid.
            let rows = RenderTestSupport.renderRows("\r\n \(Character(scalar))", columns: 3, rows: 3)
            let canvas = try RenderTestSupport.draw(rows, columns: 3, renderer: renderer)
            let cell = renderer.cellRect(row: 1, column: 1)
            let inside = canvas.inkPixels(in: cell, background: background).count
            let all = canvas.inkPixels(
                in: renderer.rowRect(0, columns: 3).union(renderer.rowRect(2, columns: 3))
                    .union(renderer.cellRect(row: 1, column: 0, span: 3)),
                background: background
            ).count
            #expect(inside > 0, "U+\(String(scalar.value, radix: 16)) drew nothing")
            #expect(all == inside, "U+\(String(scalar.value, radix: 16)) drew outside its cell")
        }
        #expect(renderer.glyphs.cachedGlyphCount == 0)
    }

    @Test func doubleCornerKeepsItsGap() throws {
        let axis = TerminalBoxAxis(length: 9, light: 1)
        let geometry = TerminalBoxLineGeometry(x: axis, y: axis)
        let rects = try geometry.rects(for: #require(TerminalBoxArms(code: ".dd.")))
        // ╔: right arm (top line from the outer corner, bottom line from the inner corner), down arm likewise.
        #expect(rects == [
            TerminalBoxPixelRect(minX: 3, minY: 3, maxX: 9, maxY: 4),
            TerminalBoxPixelRect(minX: 5, minY: 5, maxX: 9, maxY: 6),
            TerminalBoxPixelRect(minX: 3, minY: 3, maxX: 4, maxY: 9),
            TerminalBoxPixelRect(minX: 5, minY: 5, maxX: 6, maxY: 9),
        ])
    }

    @Test func singleArmStopsOnTheNearLineOfAContinuingDoubleLine() throws {
        let axis = TerminalBoxAxis(length: 9, light: 1)
        let geometry = TerminalBoxLineGeometry(x: axis, y: axis)
        // ╤: the down arm starts on the lower line of the double horizontal (row 5), not across its gap (row 4).
        let rects = try geometry.rects(for: #require(TerminalBoxArms(code: ".dld")))
        #expect(rects.contains(TerminalBoxPixelRect(minX: 4, minY: 5, maxX: 5, maxY: 9)))
    }

    private struct ShapeMismatch: Error {}
}
