import SwiftUI

/// A Floating Glass empty state (centred, or at the top of the sidebar: `EmptyStatePlacement`) (spec §2, handoff item
/// 10): the glyph on a `CardBackground` plate with a
/// `Separator` edge (56 pt r14 with a 24 pt glyph for the editor, 48 pt r12 with 22 pt for the terminal and sidebar),
/// the title (15 / 14 semibold), one 12.5 pt sentence, then key cap hints, or a primary button (with its shortcut), a
/// secondary chip button (`action`) and an `AccentText` link.
struct EmptyStateView: View {
    let style: EmptyStateStyle
    let systemImage: String
    let title: Text
    var message: Text?
    /// Lets the user select and copy the message (error details).
    var isMessageSelectable = false
    var hints: [EmptyStateHint] = []
    var primary: LabeledAction?
    /// The primary button's shortcut, shown after its title.
    var primaryShortcut: ShortcutAction?
    /// The secondary chip button.
    var action: LabeledAction?
    var link: LabeledAction?
    /// Centred, or at the top of the sidebar.
    var placement: EmptyStatePlacement = .centred
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    var body: some View {
        VStack(spacing: 0) {
            plate
                .padding(.bottom, Layout.emptyStatePlateGap)
            title
                .font(style.titleFont)
                .foregroundStyle(palette.label)
            if let message {
                messageText(message)
                    .font(Typography.emptyStateMessage)
                    .foregroundStyle(palette.secondaryLabel)
                    .padding(.top, Layout.emptyStateTextGap)
            }
            if !hints.isEmpty {
                EmptyStateHintsView(hints: hints)
                    .padding(.top, Layout.emptyStateActionsGap)
            }
            if primary != nil || action != nil {
                buttons
                    .padding(.top, Layout.emptyStateActionsGap)
            }
            if let link {
                linkButton(link)
                    .padding(.top, Layout.emptyStateTextGap)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, style.sidePadding)
        .padding(.top, placement.topPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: placement.alignment)
    }

    private var plate: some View {
        let shape = RoundedRectangle(cornerRadius: style.plateRadius, style: .continuous)
        return Image(systemName: systemImage)
            .font(Typography.emptyStateGlyph(pointSize: style.glyphSize))
            .foregroundStyle(palette.secondaryLabel)
            .frame(width: style.plateSize, height: style.plateSize)
            .background(palette.cardBackground, in: shape)
            .overlay { shape.strokeBorder(palette.separator, lineWidth: Layout.emptyStatePlateStrokeWidth) }
            .accessibilityHidden(true)
    }

    @ViewBuilder private func messageText(_ message: Text) -> some View {
        if isMessageSelectable {
            message.textSelection(.enabled)
        } else {
            message
        }
    }

    private var buttons: some View {
        HStack(spacing: Layout.emptyStateItemGap) {
            if let primary {
                Button(action: primary.perform) {
                    buttonLabel(primary, shortcut: primaryShortcut)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!primary.isEnabled)
            }
            if let action {
                Button(action: action.perform) {
                    buttonLabel(action, shortcut: nil)
                }
                .buttonStyle(SecondaryChipButtonStyle())
                .disabled(!action.isEnabled)
            }
        }
    }

    private func buttonLabel(_ action: LabeledAction, shortcut: ShortcutAction?) -> some View {
        HStack(spacing: Layout.emptyStateButtonInnerGap) {
            if let systemImage = action.systemImage {
                Image(systemName: systemImage)
                    .accessibilityHidden(true)
            }
            action.title
            if let shortcut, let key = keymap.shortcut(for: shortcut) {
                Text(verbatim: key.displayText())
                    .font(Typography.keyCapHint)
                    .accessibilityHidden(true)
            }
        }
    }

    private func linkButton(_ link: LabeledAction) -> some View {
        Button(action: link.perform) {
            link.title
                .font(Typography.emptyStateMessage)
                .foregroundStyle(palette.accentText)
        }
        .buttonStyle(.plain)
        .disabled(!link.isEnabled)
        .opacity(link.isEnabled ? Layout.fullOpacity : Layout.secondaryButtonDisabledOpacity)
    }
}
