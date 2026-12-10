import SwiftUI

/// The alpha mask of the overflowing terminal strip's scroll view (brief 42 Peer 6): opaque, fading to clear over
/// `Layout.terminalStripFadeWidth` at an edge past which pills are hidden, so the edge reads as "more this way".
/// No fade on an edge with nothing hidden. Only its alpha matters.
struct TerminalStripEdgeFade: View {
    let leading: Bool
    let trailing: Bool

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            if leading {
                LinearGradient(colors: [palette.clear, palette.label], startPoint: .leading, endPoint: .trailing)
                    .frame(width: scale.length(Layout.terminalStripFadeWidth))
            }
            Rectangle()
            if trailing {
                LinearGradient(colors: [palette.label, palette.clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: scale.length(Layout.terminalStripFadeWidth))
            }
        }
    }
}
