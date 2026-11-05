import SwiftUI

/// A keyboard shortcut drawn as a key cap (Floating Glass spec §9): 10.5 pt medium `SecondaryLabel` text on
/// `CardBackground` with a 1 pt `Separator` edge, radius `Layout.Radius.keyCap`. Never narrower than tall
/// (`KeyCapLayout`), so a one-glyph cap is square. Used by the Welcome window (⌘O), the empty states' hints and the
/// rail popover. Decorative: hidden from accessibility, since the button's own shortcut is announced.
struct KeyCapView: View {
    let text: String
    @Environment(\.palette) private var palette

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.keyCap, style: .continuous)
    }

    var body: some View {
        KeyCapLayout {
            Text(verbatim: text)
                .font(Typography.keyCapGlyph)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, Layout.keyCapHorizontalPadding)
                .padding(.vertical, Layout.keyCapVerticalPadding)
        }
        .background(palette.cardBackground, in: shape)
        .overlay {
            shape.strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
        }
        .accessibilityHidden(true)
    }
}
