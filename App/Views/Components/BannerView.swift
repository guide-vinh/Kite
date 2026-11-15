import SwiftUI

/// A tinted bar with a glyph, a message in the style's font, an optional trailing text button (`action`, e.g. the
/// watcher's Retry) and an optional trailing dismiss button (its title is the accessibility label). Used by the error
/// banner, the merge/rebase banner and the terminal fallback notice.
struct BannerView: View {
    let style: BannerStyle
    let message: Text
    var isSelectable = false
    var action: LabeledAction?
    var dismiss: LabeledAction?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    /// The dismiss "×" is grey like every other close glyph (tabs, editor), not the borderless button's accent
    /// (UX2-13).
    static let dismissGlyphColor = ColorAssetName.secondaryLabel

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.spacingMedium)) {
            Image(systemName: style.systemImage)
                .foregroundStyle(style.iconColor)
                .accessibilityHidden(true)
            messageText
                .foregroundStyle(style.textColor ?? palette.label)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let action {
                actionButton(action)
            }
            if let dismiss {
                dismissButton(dismiss)
            }
        }
        .uiFont(style.font)
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, scale.length(Layout.spacingMedium))
        .frame(minHeight: minHeight)
        .background { background }
        .padding(.horizontal, outerHorizontalPadding)
        .padding(.vertical, outerVerticalPadding)
    }

    @ViewBuilder private var messageText: some View {
        if isSelectable {
            message.textSelection(.enabled)
        } else {
            message
        }
    }

    @ViewBuilder private var background: some View {
        switch style.shape {
        case .bar:
            style.background.overlay(alignment: .bottom) {
                if let border = style.border {
                    border.frame(height: Layout.hairlineWidth)
                }
            }
        case .inset:
            RoundedRectangle(cornerRadius: Layout.Radius.group)
                .fill(style.background)
                .overlay {
                    if let border = style.border {
                        RoundedRectangle(cornerRadius: Layout.Radius.group)
                            .strokeBorder(border, lineWidth: Layout.hairlineWidth)
                    }
                }
        }
    }

    private func actionButton(_ action: LabeledAction) -> some View {
        Button {
            action.perform()
        } label: {
            action.title
                .lineLimit(1)
                .fixedSize()
        }
        .buttonStyle(.borderless)
        .foregroundStyle(palette.accentText)
        .disabled(!action.isEnabled)
    }

    private func dismissButton(_ dismiss: LabeledAction) -> some View {
        Button {
            dismiss.perform()
        } label: {
            Image(systemName: dismiss.systemImage ?? SymbolName.dismiss)
                .foregroundStyle(palette.asset(Self.dismissGlyphColor))
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(dismiss.title)
        .help(dismiss.title)
    }

    private var horizontalPadding: CGFloat {
        style.shape == .bar ? scale.length(Layout.spacingLarge) : scale.length(Layout.spacingMedium)
    }

    /// Bars keep the 32 pt bar height; inset banners size to their text.
    private var minHeight: CGFloat? {
        style.shape == .bar ? scale.length(Layout.barMinHeight) : nil
    }

    /// Inset banners line up with the sidebar's 12 pt content edge.
    private var outerHorizontalPadding: CGFloat {
        style.shape == .bar ? 0 : scale.length(Layout.spacingLarge)
    }

    private var outerVerticalPadding: CGFloat {
        style.shape == .bar ? 0 : scale.length(Layout.spacingMedium)
    }
}
