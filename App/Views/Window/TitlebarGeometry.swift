import AppKit

/// Where the traffic lights are: the height of their row and where content after them may start (zoom button's
/// right edge plus a gap). The sidebar's top row and the main column's top row (editor tab strip or drag strip) use
/// it, so they follow the real window on every macOS version instead of a mock value.
struct TitlebarGeometry: Sendable, Equatable {
    /// Height of the traffic-light row, from the window's top edge.
    var rowHeight: CGFloat
    /// Window x where content after the traffic lights starts.
    var leadingInset: CGFloat

    /// The values measured on the development machine (`Layout`), used until a window reports its own.
    static let measuredDefault = TitlebarGeometry(
        rowHeight: Layout.titlebarRowHeight,
        leadingInset: Layout.trafficLightsTrailingEdge + Layout.titlebarNameGap
    )

    /// Reads the geometry from a window with full-size content; `nil` when it has no title bar or zoom button.
    @MainActor
    init?(window: NSWindow, nameGap: CGFloat = Layout.titlebarNameGap) {
        guard let contentView = window.contentView,
              let zoomButton = window.standardWindowButton(.zoomButton)
        else {
            return nil
        }
        let rowHeight = contentView.bounds.height - window.contentLayoutRect.height
        guard rowHeight > 0 else {
            return nil // No title bar over the content (not full-size content).
        }
        let zoomFrame = zoomButton.convert(zoomButton.bounds, to: nil)
        self.init(rowHeight: rowHeight, leadingInset: zoomFrame.maxX + nameGap)
    }

    init(rowHeight: CGFloat, leadingInset: CGFloat) {
        self.rowHeight = rowHeight
        self.leadingInset = leadingInset
    }
}
