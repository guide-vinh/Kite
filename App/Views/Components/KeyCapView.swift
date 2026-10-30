import SwiftUI

/// A keyboard shortcut drawn as a small key cap (secondary text in a capsule of the card fill with a hairline
/// separator stroke), e.g. the Welcome screen's ⌘O beside Open Folder…. Decorative: hidden from accessibility, since
/// the button's own shortcut is announced.
struct KeyCapView: View {
    let text: String
    @Environment(\.palette) private var palette

    var body: some View {
        Text(verbatim: text)
            .font(Typography.callout)
            .foregroundStyle(palette.secondaryLabel)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, Layout.keyCapHorizontalPadding)
            .padding(.vertical, Layout.keyCapVerticalPadding)
            .background(palette.cardBackground, in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
            }
            .accessibilityHidden(true)
    }
}
