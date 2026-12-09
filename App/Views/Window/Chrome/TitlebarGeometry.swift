import AppKit

/// Where the traffic lights are: the height of their row, where content after them may start (zoom button's right edge
/// plus a gap) and where the buttons begin and end. The sidebar's top row and the main column's top row (editor tab
/// strip or drag strip) use it, so they follow the real window on every macOS version instead of a mock value.
struct TitlebarGeometry: Sendable, Equatable {
    /// Height of the traffic-light row, from the window's top edge.
    var rowHeight: CGFloat
    /// Window x where content after the traffic lights starts.
    var leadingInset: CGFloat
    /// Window x of the close button's left edge.
    var buttonsLeadingEdge: CGFloat
    /// Window x of the zoom button's right edge.
    var buttonsTrailingEdge: CGFloat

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
        let closeFrame = window.standardWindowButton(.closeButton).map { $0.convert($0.bounds, to: nil) }
        self.init(
            rowHeight: rowHeight,
            leadingInset: zoomFrame.maxX + nameGap,
            buttonsLeadingEdge: closeFrame?.minX ?? Layout.trafficLightsLeadingEdge,
            buttonsTrailingEdge: zoomFrame.maxX
        )
    }

    /// `buttonsTrailingEdge` defaults to `leadingInset` less the name gap; the buttons' edges to the measured ones.
    init(
        rowHeight: CGFloat,
        leadingInset: CGFloat,
        buttonsLeadingEdge: CGFloat = Layout.trafficLightsLeadingEdge,
        buttonsTrailingEdge: CGFloat? = nil
    ) {
        self.rowHeight = rowHeight
        self.leadingInset = leadingInset
        self.buttonsLeadingEdge = buttonsLeadingEdge
        self.buttonsTrailingEdge = buttonsTrailingEdge ?? leadingInset - Layout.titlebarNameGap
    }
}
