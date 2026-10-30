import SwiftUI

/// A centered empty state: a 28 pt secondary glyph, a short title, an optional callout description and at most one
/// bordered action.
struct EmptyStateView: View {
    let style: EmptyStateStyle
    let systemImage: String
    let title: Text
    var message: Text?
    /// Lets the user select and copy the message (error details).
    var isMessageSelectable = false
    var action: LabeledAction?
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: Layout.spacingMedium) {
            Image(systemName: systemImage)
                .font(Typography.emptyStateIcon)
                .foregroundStyle(palette.secondaryLabel)
                .accessibilityHidden(true)
            title
                .font(style.titleFont)
                .foregroundStyle(palette.label)
            if let message {
                messageText(message)
                    .font(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
            }
            if let action {
                actionButton(action)
                    .padding(.top, Layout.spacingXSmall)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Layout.spacingXXLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private func messageText(_ message: Text) -> some View {
        if isMessageSelectable {
            message.textSelection(.enabled)
        } else {
            message
        }
    }

    private func actionButton(_ action: LabeledAction) -> some View {
        Button {
            action.perform()
        } label: {
            if let systemImage = action.systemImage {
                Label {
                    action.title
                } icon: {
                    Image(systemName: systemImage)
                }
            } else {
                action.title
            }
        }
        .buttonStyle(.bordered)
        .disabled(!action.isEnabled)
    }
}
