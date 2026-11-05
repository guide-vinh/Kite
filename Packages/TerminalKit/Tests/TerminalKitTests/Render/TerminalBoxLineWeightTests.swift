import CoreGraphics
import TerminalCore
@testable import TerminalKit
import Testing

/// Box-drawing line weights in device pixels (TE-REN-03, fix round B-1): a light line is at least
/// `TerminalBoxLayout.minimumLightLinePoints` thick, a heavy line is visibly heavier, and the two strokes of a double
/// line stay apart inside the cell, at 12, 16 and 20 pt, 1× and 2×.
@MainActor
struct TerminalBoxLineWeightTests {
    /// Runs of consecutive lit device pixels across the line `character` drawn alone in a 1 × 1 grid, measured
    /// through the middle of the cell (rows for a horizontal line, columns for a vertical one).
    private static func runs(
        of character: Character, horizontal: Bool, renderer: TerminalGridRenderer
    ) throws -> (runs: [Int], gaps: [Int], cell: Int) {
        let canvas = try RenderTestSupport.draw(
            RenderTestSupport.renderRows(String(character), columns: 1, rows: 1), columns: 1, renderer: renderer
        )
        let scale = renderer.metrics.scale
        let width = Int((renderer.metrics.cellWidth * scale).rounded())
        let height = Int((renderer.metrics.cellHeight * scale).rounded())
        let background = renderer.colors.palette.background
        let across = horizontal ? height : width
        let lit = (0 ..< across).map { index in
            let pixel = horizontal ? canvas.pixel(x: width / 2, y: index) : canvas.pixel(x: index, y: height / 2)
            return pixel != background
        }
        // Lengths of the alternating lit / unlit stretches, from the first lit pixel to the last.
        var stretches: [(isLit: Bool, length: Int)] = []
        for isLit in lit.drop(while: { !$0 }) {
            if stretches.last?.isLit == isLit {
                stretches[stretches.count - 1].length += 1
            } else {
                stretches.append((isLit, 1))
            }
        }
        if stretches.last?.isLit == false {
            stretches.removeLast()
        }
        let runs = stretches.filter(\.isLit).map(\.length)
        let gaps = stretches.filter { !$0.isLit }.map(\.length)
        return (runs, gaps, across)
    }

    @Test(arguments: TerminalBoxDrawingGapTests.sizes, RenderTestSupport.scales)
    func lightHeavyAndDoubleLinesKeepTheirWeights(size: Double, scale: CGFloat) throws {
        let renderer = try RenderTestSupport.renderer(scale: scale, size: size)
        let minimum = Int((TerminalBoxLayout.minimumLightLinePoints * scale).rounded(.up))
        let label = "\(size)pt @\(scale)x"
        for horizontal in [true, false] {
            let light = try Self.runs(of: horizontal ? "─" : "│", horizontal: horizontal, renderer: renderer)
            let heavy = try Self.runs(of: horizontal ? "━" : "┃", horizontal: horizontal, renderer: renderer)
            let double = try Self.runs(of: horizontal ? "═" : "║", horizontal: horizontal, renderer: renderer)
            #expect(light.runs.count == 1 && heavy.runs.count == 1, "\(label)")
            let lightWidth = try #require(light.runs.first)
            #expect(lightWidth >= minimum, "light \(lightWidth) px \(label)")
            #expect(heavy.runs == [lightWidth * TerminalBoxLayout.heavyLightMultiple], "heavy \(label)")
            // Two strokes of the light width with a gap between them, all inside the cell.
            #expect(double.runs == [lightWidth, lightWidth], "double \(double.runs) \(label)")
            #expect(double.gaps.count == 1 && double.gaps.allSatisfy { $0 >= 1 }, "double gap \(label)")
            #expect(double.runs.reduce(0, +) + double.gaps.reduce(0, +) < double.cell, "double fits \(label)")
        }
    }

    @Test func lightLineIsOnePointAtLeast() {
        // A hairline font line (0.5 pt) still draws 1 px at 1× and 2 px at 2×; a thicker font line wins.
        #expect(TerminalBoxPainter.lightPixels(lineThickness: 0.5, scale: 1) == 1)
        #expect(TerminalBoxPainter.lightPixels(lineThickness: 0.5, scale: 2) == 2)
        #expect(TerminalBoxPainter.lightPixels(lineThickness: 1.5, scale: 2) == 3)
    }
}
