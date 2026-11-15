import SwiftUI

/// Tells whether the modified text is truncated (UX1-15): it measures the text as laid out against `ideal`, the same
/// text measured hidden at its natural one-line width, and reports changes to `isTruncated` (`HoverTooltip`). The
/// hidden copy takes no room, draws nothing and is not read by VoiceOver.
struct TruncationReader<Ideal: View>: ViewModifier {
    let ideal: Ideal
    @Binding var isTruncated: Bool

    @State private var idealWidth: CGFloat?
    @State private var shownWidth: CGFloat?

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { width in
                shownWidth = width
                report()
            }
            .background(alignment: .leading) {
                ideal
                    .fixedSize()
                    .hidden()
                    .accessibilityHidden(true)
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.width
                    } action: { width in
                        idealWidth = width
                        report()
                    }
            }
    }

    private func report() {
        let truncated = HoverTooltip.isTruncated(ideal: idealWidth, shown: shownWidth)
        if truncated != isTruncated {
            isTruncated = truncated
        }
    }
}

extension View {
    /// Reports into `isTruncated` whether this text is narrower than `ideal` (see `TruncationReader`).
    func readsTruncation(ideal: some View, into isTruncated: Binding<Bool>) -> some View {
        modifier(TruncationReader(ideal: ideal, isTruncated: isTruncated))
    }
}
