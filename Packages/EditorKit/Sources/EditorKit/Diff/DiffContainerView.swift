import AppKit

/// Lays out the columns side by side (one for unified, two halves with a hairline for split).
final class DiffContainerView: NSView {
    var columns: [NSScrollView] = [] {
        didSet {
            subviews = columns
            needsLayout = true
            needsDisplay = true
        }
    }

    var separatorColor: NSColor = .separatorColor {
        didSet {
            needsDisplay = true
        }
    }

    /// Runs after the columns got their frames.
    var didLayout: (() -> Void)?

    override func layout() {
        super.layout()
        let separator = columns.count > 1 ? CGFloat(EditorLayout.diffColumnSeparatorWidth) : 0
        let width = ((bounds.width - separator) / CGFloat(max(1, columns.count))).rounded(.down)
        var x: CGFloat = 0
        for (index, column) in columns.enumerated() {
            let isLast = index == columns.count - 1
            column.frame = NSRect(x: x, y: 0, width: isLast ? bounds.width - x : width, height: bounds.height)
            x += width + separator
        }
        didLayout?()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard columns.count > 1, let first = columns.first else {
            return
        }
        separatorColor.setFill()
        NSRect(
            x: first.frame.maxX, y: 0, width: CGFloat(EditorLayout.diffColumnSeparatorWidth), height: bounds.height
        ).intersection(dirtyRect).fill()
    }
}
