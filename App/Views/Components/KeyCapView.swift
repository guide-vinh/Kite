import SwiftUI

/// A keyboard shortcut drawn as a small key cap (secondary text on the card fill with a hairline separator stroke),
/// e.g. the Welcome screen's ⌘O beside Open Folder…, or the rail popover's "⌥" "⌘" "2". Never narrower than tall
/// (`KeyCapLayout`): a one-glyph cap is a rounded square (`Layout.projectRailKeyCapRadius`), a wider one a capsule.
/// Decorative: hidden from accessibility, since the button's own shortcut is announced.
struct KeyCapView: View {
    let text: String
    @Environment(\.palette) private var palette

    private var isOneGlyph: Bool {
        text.count == 1
    }

    /// One glyph: a rounded square; more: a capsule, as before.
    private var shape: AnyShape {
        isOneGlyph ? AnyShape(squareShape) : AnyShape(Capsule())
    }

    private var squareShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.projectRailKeyCapRadius, style: .continuous)
    }

    var body: some View {
        KeyCapLayout {
            Text(verbatim: text)
                .font(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, Layout.keyCapHorizontalPadding)
                .padding(.vertical, Layout.keyCapVerticalPadding)
        }
        .background(palette.cardBackground, in: shape)
        .overlay {
            if isOneGlyph {
                squareShape.strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
            } else {
                Capsule().strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
            }
        }
        .accessibilityHidden(true)
    }
}
