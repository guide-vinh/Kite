import CoreGraphics
import TerminalCore
@testable import TerminalKit
import Testing

/// Neighbouring box-drawing cells join without gaps (TE-REN-03): for every light, heavy and double line character,
/// the pixels on both sides of the shared cell edge are lit, at 12, 16 and 20 pt, 1× and 2×.
@MainActor
struct TerminalBoxDrawingGapTests {
    nonisolated static let sizes: [Double] = [12, 16, 20]

    static let solidLines: [(scalar: Unicode.Scalar, arms: TerminalBoxArms)] = TerminalBoxDrawingTests.allScalars
        .compactMap { scalar in
            guard case let .lines(arms, dashes) = TerminalBoxDrawingTable.shape(for: scalar), dashes == 0 else {
                return nil
            }
            return (scalar, arms)
        }

    /// Lit device-pixel rows of column `x` (or lit columns of row `y`) between `range`.
    private static func lit(
        _ canvas: OffscreenCanvas, background: TerminalRGB, across range: Range<Int>, at index: Int, vertical: Bool
    ) -> Set<Int> {
        Set(range.filter { other in
            let pixel = vertical ? canvas.pixel(x: other, y: index) : canvas.pixel(x: index, y: other)
            return pixel != background
        })
    }

    /// The straight line of `weight` along a horizontal or vertical edge pair.
    private static func straight(_ weight: TerminalBoxLineWeight, horizontal: Bool) -> Character? {
        switch weight {
        case .none: nil
        case .light: horizontal ? "─" : "│"
        case .heavy: horizontal ? "━" : "┃"
        case .double: horizontal ? "═" : "║"
        }
    }

    /// Each arm of every solid line character, next to the straight line of the same weight on that side: the
    /// device pixels on both sides of the shared edge are lit identically.
    @Test(arguments: sizes, RenderTestSupport.scales)
    func everyArmJoinsTheNeighbouringLine(size: Double, scale: CGFloat) throws {
        let renderer = try RenderTestSupport.renderer(scale: scale, size: size)
        let background = renderer.colors.palette.background
        let width = Int((renderer.metrics.cellWidth * scale).rounded())
        let height = Int((renderer.metrics.cellHeight * scale).rounded())
        var checked = 0
        for line in Self.solidLines {
            let character = Character(line.scalar)
            for direction in TerminalBoxDirection.allCases {
                guard let other = Self.straight(line.arms[direction], horizontal: direction.isHorizontal) else {
                    continue
                }
                let pair = direction.isTowardLower ? [other, character] : [character, other]
                let text = direction.isHorizontal ? String(pair) : "\(pair[0])\r\n\(pair[1])"
                let columns = direction.isHorizontal ? 2 : 1
                let canvas = try RenderTestSupport.draw(
                    RenderTestSupport.renderRows(text, columns: columns, rows: 3 - columns),
                    columns: columns, renderer: renderer
                )
                let edge = direction.isHorizontal ? width : height
                let across = 0 ..< (direction.isHorizontal ? height : width)
                let vertical = !direction.isHorizontal
                let before = Self.lit(canvas, background: background, across: across, at: edge - 1, vertical: vertical)
                let after = Self.lit(canvas, background: background, across: across, at: edge, vertical: vertical)
                let label = "U+\(String(line.scalar.value, radix: 16)) \(direction) \(size)pt @\(scale)x"
                #expect(!before.isEmpty && before == after, "\(label)")
                checked += 1
            }
        }
        #expect(checked > Self.solidLines.count)
    }

    /// The Claude Code input box: the rounded corners meet the straight lines at every edge.
    @Test(arguments: sizes, RenderTestSupport.scales)
    func roundedInputBoxCornersJoin(size: Double, scale: CGFloat) throws {
        let renderer = try RenderTestSupport.renderer(scale: scale, size: size)
        let background = renderer.colors.palette.background
        let canvas = try RenderTestSupport.draw(
            RenderTestSupport.renderRows("╭─╮\r\n│ │\r\n╰─╯", columns: 3, rows: 3), columns: 3, renderer: renderer
        )
        let cellWidth = Int((renderer.metrics.cellWidth * scale).rounded())
        let cellHeight = Int((renderer.metrics.cellHeight * scale).rounded())
        let rows = 0 ..< 3 * cellHeight, columns = 0 ..< 3 * cellWidth
        // Each edge has a straight line on one side; its lit pixels must all be lit on the arc's side too.
        let first = (x: cellWidth, y: cellHeight), second = (x: 2 * cellWidth, y: 2 * cellHeight)
        func lit(_ index: Int, vertical: Bool) -> Set<Int> {
            Self.lit(canvas, background: background, across: vertical ? columns : rows, at: index, vertical: vertical)
        }
        let label = "\(size)pt @\(scale)x"
        #expect(!lit(first.x, vertical: false).isEmpty, "\(label)")
        #expect(lit(first.x, vertical: false).isSubset(of: lit(first.x - 1, vertical: false)), "╭─ \(label)")
        #expect(lit(second.x - 1, vertical: false).isSubset(of: lit(second.x, vertical: false)), "─╮ \(label)")
        #expect(!lit(first.y, vertical: true).isEmpty, "\(label)")
        #expect(lit(first.y, vertical: true).isSubset(of: lit(first.y - 1, vertical: true)), "╭ over │ \(label)")
        #expect(lit(second.y - 1, vertical: true).isSubset(of: lit(second.y, vertical: true)), "│ over ╰ \(label)")
    }
}
