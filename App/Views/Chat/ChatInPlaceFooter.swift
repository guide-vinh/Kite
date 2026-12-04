import SwiftUI

/// A's footer under the Chat shown in place of the terminal (CHATVIEW, design §9 mock A): the key that brings the
/// terminal back ("Back to the terminal · ⌃⌘C"); messages are typed in the Chat's composer (CHATSEND).
struct ChatInPlaceFooter: View {
    @Environment(\.keymap) private var keymap
    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.chatInPlaceFooterSpacing)) {
            Image(systemName: SymbolName.chatTypeInTerminal)
                .accessibilityHidden(true)
            Text(verbatim: ChatPaneText.typeInTerminal(
                keymap: keymap, bundle: LocalizedBundle.bundle(for: locale), locale: locale
            ))
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .uiFont(Typography.chatSecondary)
        .foregroundStyle(palette.secondaryLabel)
        .padding(.horizontal, scale.length(Layout.chatInPlaceFooterPadding))
        .frame(height: scale.length(Layout.chatInPlaceFooterHeight))
        .background(palette.contentBackground)
        .accessibilityElement(children: .combine)
    }
}
