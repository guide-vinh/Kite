import SwiftUI

/// "New messages ↓" over the Chat list's bottom while the user reads above it; a click jumps to the newest row.
struct ChatNewMessagesPill: View {
    let action: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: action) {
            HStack(spacing: scale.length(Layout.chatFooterSpacing)) {
                Text(verbatim: ChatText.newMessages(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
                Image(systemName: SymbolName.chatNewMessages)
                    .accessibilityHidden(true)
            }
            .uiFont(Typography.chatSecondary)
            .foregroundStyle(palette.onSelection)
            .padding(.horizontal, scale.length(Layout.chatPillHorizontalPadding))
            .padding(.vertical, scale.length(Layout.chatPillVerticalPadding))
            .background(palette.primaryButtonFill, in: Capsule())
            .fixedSize()
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
