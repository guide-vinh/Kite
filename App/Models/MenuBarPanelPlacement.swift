import CoreGraphics

/// Where the menu bar's AI sessions panel goes (step 51): its top edge `Layout.menuBarPanelGap` under the status item,
/// centred on it, kept `Layout.menuBarPanelScreenMargin` inside the screen's sides (an item near the right edge pulls
/// the panel left). Screen coordinates (origin bottom left). Pure.
enum MenuBarPanelPlacement {
    static func frame(size: CGSize, below item: CGRect, screen: CGRect) -> CGRect {
        let margin = Layout.menuBarPanelScreenMargin
        let centred = item.midX - size.width / 2
        let rightmost = screen.maxX - margin - size.width
        let x = max(min(centred, rightmost), screen.minX + margin)
        let y = item.minY - Layout.menuBarPanelGap - size.height
        return CGRect(x: x, y: y, width: size.width, height: size.height)
    }

    /// Whether a click at `point` is on the status item, its edges included (the pointer stops at the screen's top
    /// edge).
    static func isOnItem(_ point: CGPoint, item: CGRect?) -> Bool {
        guard let item else {
            return false
        }
        return (item.minX ... item.maxX).contains(point.x) && (item.minY ... item.maxY).contains(point.y)
    }
}
