import SwiftUI

/// A keyboard shortcut drawn as a small key cap (secondary text in a capsule of the card fill with a hairline
/// separator stroke), e.g. the Welcome screen's ⌘O beside Open Folder…. Decorative: hidden from accessibility, since
/// the button's own shortcut is announced.
struct KeyCapView: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(Typography.callout)
            .foregroundStyle(Palette.secondaryLabel)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, Layout.keyCapHorizontalPadding)
            .padding(.vertical, Layout.keyCapVerticalPadding)
            .background(Palette.cardBackground, in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(Palette.separator, lineWidth: Layout.hairlineWidth)
            }
            .accessibilityHidden(true)
    }
}
