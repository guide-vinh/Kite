import SwiftUI

/// The terminal panel with its image viewer (G11, ADR "G11: the image viewer is a pane over the terminal"): while the
/// viewer is open it covers the trailing `Layout.terminalImageViewerWidthFraction` of the panel (the whole panel when
/// that would leave either side under `Layout.terminalImageViewerMinWidth`), behind a hairline. The terminal underneath
/// keeps its size, so the running program is never resized by opening or closing an image.
struct TerminalImageViewerPane<Terminal: View>: View {
    let viewer: TerminalImageViewerViewModel
    @ViewBuilder let terminal: Terminal

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .trailing) {
                terminal
                if viewer.isOpen {
                    HStack(spacing: 0) {
                        Rectangle()
                            .fill(palette.separator)
                            .frame(width: Layout.terminalImageViewerDivider)
                        TerminalImageViewerView(viewer: viewer)
                    }
                    .frame(width: Self.width(in: geometry.size.width, minimum: scale.length(
                        Layout.terminalImageViewerMinWidth
                    )))
                }
            }
        }
    }

    /// The viewer's width in a panel `width` wide: its share, or the whole panel when a side would be too narrow.
    static func width(in width: CGFloat, minimum: CGFloat) -> CGFloat {
        guard width >= minimum * 2 else {
            return max(width, 0)
        }
        return max(minimum, (width * Layout.terminalImageViewerWidthFraction).rounded())
    }
}
