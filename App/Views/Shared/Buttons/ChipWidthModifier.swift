import SwiftUI

/// Sizes a chip (editor tab, terminal pill) to its content, clamped to `minimum ... maximum`: a short title still gets
/// the minimum width, a long one truncates at the maximum. The strip lowers `maximum` when its chips must shrink
/// (`TerminalTabStripLayout`).
struct ChipWidthModifier: ViewModifier {
    let minimum: CGFloat
    let maximum: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(minWidth: minimum, maxWidth: max(minimum, maximum))
            .fixedSize(horizontal: true, vertical: false)
    }
}

extension View {
    /// Content-sized between `minimum` and `maximum` (see `ChipWidthModifier`).
    func chipWidth(minimum: CGFloat, maximum: CGFloat) -> some View {
        modifier(ChipWidthModifier(minimum: minimum, maximum: maximum))
    }
}
