import SwiftUI

/// The header of the Chat pane beside the terminal (CHATVIEW, design §9 mock B): the Chat symbol and name, the
/// session's title (or "read-only · type in the terminal" while it has none), then Maximize / Restore (when the pane
/// can grow) and Close. Each button has its name as help and VoiceOver label.
struct ChatPaneHeader: View {
    let chat: ChatViewModel
    let isMaximized: Bool
    /// Maximize shows (not while the pane already covers the terminal for want of room).
    let canMaximize: Bool
    let onMaximize: () -> Void
    let onClose: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.chatPaneHeaderSpacing)) {
            Image(systemName: SymbolName.chatToggle)
                .foregroundStyle(palette.secondaryLabel)
                .accessibilityHidden(true)
            Text(verbatim: ChatPaneText.title(bundle: bundle, locale: locale))
                .uiFont(Typography.chatPaneTitle)
                .foregroundStyle(palette.label)
                .fixedSize()
            Text(verbatim: chat.title ?? ChatPaneText.readOnly(bundle: bundle, locale: locale))
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 0)
            if canMaximize {
                button(
                    ChatPaneText.maximize(isMaximized: isMaximized, bundle: bundle, locale: locale),
                    symbol: isMaximized ? SymbolName.chatRestore : SymbolName.chatMaximize,
                    isOn: isMaximized, action: onMaximize
                )
            }
            button(ChatPaneText.close(bundle: bundle, locale: locale), symbol: SymbolName.chatClose, action: onClose)
        }
        .uiFont(Typography.chatSecondary)
        .padding(.horizontal, scale.length(Layout.chatPaneHeaderPadding))
        .frame(height: scale.length(Layout.chatPaneHeaderHeight))
        .accessibilityElement(children: .contain)
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private func button(
        _ title: String, symbol: String, isOn: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
        }
        .buttonStyle(IconButtonStyle(surface: .panel, isOn: isOn))
        .takesFirstClick()
        .help(title)
        .accessibilityLabel(Text(verbatim: title))
    }
}
