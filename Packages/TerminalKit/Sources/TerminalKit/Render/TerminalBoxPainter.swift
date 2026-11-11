import CoreGraphics
import TerminalCore

/// Draws one box-drawing or block-element character into its cell as rects and paths (TE-REN-03), in a flipped
/// user space in points whose cell origins lie on device pixels. Straight lines and blocks are whole-pixel rects
/// reaching the cell edges, so neighbouring cells join without gaps; arcs and diagonals are anti-aliased strokes of
/// the light line width.
struct TerminalBoxPainter: Sendable {
    /// Device pixels per point.
    let scale: CGFloat
    /// Light line thickness in device pixels: the font's underline thickness (see `TerminalCellMetrics`), at least
    /// `TerminalBoxLayout.minimumLightLinePoints`.
    let lightPixels: Int

    init(metrics: TerminalCellMetrics) {
        scale = metrics.scale
        lightPixels = Self.lightPixels(lineThickness: metrics.lineThickness, scale: metrics.scale)
    }

    /// The light line width in whole device pixels for a font line thickness (points) at `scale`.
    static func lightPixels(lineThickness: CGFloat, scale: CGFloat) -> Int {
        max(
            Int((lineThickness * scale).rounded()),
            Int((TerminalBoxLayout.minimumLightLinePoints * scale).rounded(.up)),
            Int(TerminalRenderLayout.minimumLineDevicePixels)
        )
    }

    func draw(
        _ shape: TerminalBoxShape, in cell: CGRect, color: TerminalRGB, colors: TerminalColorCache, context: CGContext
    ) {
        let geometry = TerminalBoxLineGeometry(x: axis(cell.width), y: axis(cell.height))
        let fill = colors.color(color)
        context.setFillColor(fill)
        switch shape {
        case let .lines(arms, dashes):
            let rects = dashes > 0 ? dashedRects(arms, dashes: dashes, geometry) : geometry.rects(for: arms)
            context.fill(rects.map { points($0, in: cell) })
        case let .arc(corner):
            strokeArc(corner, in: cell, geometry, color: fill, context)
        case let .diagonals(rising, falling):
            strokeDiagonals(rising: rising, falling: falling, in: cell, color: fill, context)
        case let .blocks(blocks):
            context.fill(blocks.map { points(pixels($0, geometry), in: cell) })
        case let .shade(opacity):
            context.setFillColor(colors.color(color, alpha: opacity))
            context.fill(cell)
        case let .rules(rules):
            context.fill(rules.map { points($0.pixelRect(x: geometry.x, y: geometry.y), in: cell) })
        }
    }

    private func axis(_ points: CGFloat) -> TerminalBoxAxis {
        TerminalBoxAxis(length: Int((points * scale).rounded()), light: lightPixels)
    }

    /// `rect` (device pixels from the cell origin) in points.
    private func points(_ rect: TerminalBoxPixelRect, in cell: CGRect) -> CGRect {
        CGRect(
            x: cell.minX + CGFloat(rect.minX) / scale,
            y: cell.minY + CGFloat(rect.minY) / scale,
            width: CGFloat(rect.maxX - rect.minX) / scale,
            height: CGFloat(rect.maxY - rect.minY) / scale
        )
    }

    private func pixels(_ block: TerminalBoxEighths, _ geometry: TerminalBoxLineGeometry) -> TerminalBoxPixelRect {
        func edge(_ eighths: Int, _ length: Int) -> Int {
            Int((CGFloat(eighths * length) / CGFloat(TerminalBoxLayout.eighths)).rounded())
        }
        return TerminalBoxPixelRect(
            minX: edge(block.minX, geometry.x.length), minY: edge(block.minY, geometry.y.length),
            maxX: edge(block.maxX, geometry.x.length), maxY: edge(block.maxY, geometry.y.length)
        )
    }

    /// A straight dashed line (`┄ ┆ ╌ ╎ …`) across the whole cell: `dashes` dashes of one whole-pixel length, each
    /// centred in its share of the cell, so the pattern continues evenly into the next cell (gaps differ by at most
    /// one pixel when the cell does not divide evenly).
    private func dashedRects(
        _ arms: TerminalBoxArms, dashes: Int, _ geometry: TerminalBoxLineGeometry
    ) -> [TerminalBoxPixelRect] {
        let isHorizontal = arms.left != .none || arms.right != .none
        let along = isHorizontal ? geometry.x : geometry.y
        let across = isHorizontal ? geometry.y : geometry.x
        let weight = isHorizontal ? arms.left : arms.up
        let band = across.band(thickness: across.thickness(weight))
        let period = CGFloat(along.length) / CGFloat(dashes)
        let minimum = Int(TerminalRenderLayout.minimumLineDevicePixels)
        let gap = max(minimum, Int((period * TerminalBoxLayout.dashGapFraction).rounded()))
        let dash = max(minimum, Int(period.rounded(.down)) - gap)
        return (0 ..< dashes).map { index in
            let start = Int((CGFloat(index) * period + (period - CGFloat(dash)) / 2).rounded(.down))
            let end = start + dash
            return isHorizontal
                ? TerminalBoxPixelRect(minX: start, minY: band.lower, maxX: end, maxY: band.upper)
                : TerminalBoxPixelRect(minX: band.lower, minY: start, maxX: band.upper, maxY: end)
        }
    }
}
