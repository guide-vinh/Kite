import AppKit

/// Composes captured window images into one contact sheet: a grid of cells, each image scaled by `scale` with a
/// caption under it, on the window background of `appearance`. AppKit drawing only (no external tools).
@MainActor
struct SnapshotSheet {
    struct Cell {
        let image: NSBitmapImageRep
        let caption: String
    }

    let columns: Int
    /// Scale applied to each captured image's pixel size (0.5 turns a 2× capture into its size in points).
    let scale: CGFloat
    let appearance: NSAppearance.Name
    /// Margin around the sheet and gap between cells, in pixels.
    var gap: CGFloat = 48
    /// Height of the caption band under each cell, in pixels.
    var captionHeight: CGFloat = 72
    /// Caption font size, in pixels.
    var captionSize: CGFloat = 32

    /// The sheet of `cells` in rows of `columns`, or `nil` when there are no cells or no bitmap context.
    func compose(_ cells: [Cell]) -> NSBitmapImageRep? {
        guard let first = cells.first, columns > 0 else {
            return nil
        }
        let cellWidth = CGFloat(first.image.pixelsWide) * scale
        let cellHeight = CGFloat(first.image.pixelsHigh) * scale
        let rows = (cells.count + columns - 1) / columns
        let width = gap + CGFloat(columns) * (cellWidth + gap)
        let height = gap + CGFloat(rows) * (cellHeight + captionHeight + gap)
        guard let sheet = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(width), pixelsHigh: Int(height), bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
            bitsPerPixel: 0
        ), let context = NSGraphicsContext(bitmapImageRep: sheet) else {
            return nil
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        (NSAppearance(named: appearance) ?? NSAppearance.currentDrawing()).performAsCurrentDrawingAppearance {
            NSColor.windowBackgroundColor.setFill()
            NSRect(x: 0, y: 0, width: width, height: height).fill()
            for (index, cell) in cells.enumerated() {
                let column = CGFloat(index % columns)
                let row = CGFloat(index / columns)
                let x = gap + column * (cellWidth + gap)
                // AppKit's origin is bottom-left: row 0 is drawn at the top.
                let top = height - gap - row * (cellHeight + captionHeight + gap)
                cell.image.draw(
                    in: NSRect(x: x, y: top - cellHeight, width: cellWidth, height: cellHeight),
                    from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil
                )
                drawCaption(cell.caption, x: x, width: cellWidth, bottom: top - cellHeight - captionHeight)
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        return sheet
    }

    private func drawCaption(_ caption: String, x: CGFloat, width: CGFloat, bottom: CGFloat) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: captionSize, weight: .semibold),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: paragraph,
        ]
        let text = NSAttributedString(string: caption, attributes: attributes)
        let textHeight = text.size().height
        text.draw(in: NSRect(x: x, y: bottom + (captionHeight - textHeight) / 2, width: width, height: textHeight))
    }
}
