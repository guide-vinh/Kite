import CoreGraphics

/// Sizes of the terminal's image viewer (G11, FR-TERM-100): a pane beside the terminal in the bottom panel.
extension Layout {
    /// The viewer's share of the terminal panel's width; the terminal keeps the rest.
    static let terminalImageViewerWidthFraction: CGFloat = 0.5
    /// The narrowest the viewer and the terminal each get (scaled); below twice this the viewer takes the whole panel.
    static let terminalImageViewerMinWidth: ScalableLength = 240
    /// Padding of the viewer's header row (file name, position, buttons).
    static let terminalImageViewerHeaderPadding: ScalableLength = 6
    /// Space between the header's items.
    static let terminalImageViewerHeaderSpacing: ScalableLength = 8
    /// Padding around a message shown instead of an image.
    static let terminalImageViewerMessagePadding: ScalableLength = 20
    /// Space between a message's symbol and its text.
    static let terminalImageViewerMessageSpacing: ScalableLength = 8
    /// Width of the line between the terminal and the viewer.
    static let terminalImageViewerDivider: CGFloat = 1
}
