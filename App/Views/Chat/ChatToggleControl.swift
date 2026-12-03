import SwiftUI

/// A tab bar's Chat control (CHATVIEW, design §9), at the strip's trailing end: beside the terminal (B) one icon
/// button, on while the tab's Chat is open; in place of the terminal (A) the "Terminal | Chat" segments. Both act on
/// `tabID` (the panel's selected tab, or the editor area's active terminal: TERMTAB, LIVE018) and are off on a tab that
/// runs no Claude Code; the hint then says why. The hint is the system tooltip on the control's container (it shows on
/// a disabled control too) and never holds the click back.
struct ChatToggleControl: View {
    let chat: TerminalChatViewModel
    /// The terminal the control acts on; `nil`: none (the control is off).
    let tabID: UUID?

    @Environment(\.keymap) private var keymap
    @Environment(\.locale) private var locale
    @Environment(\.uiScale) private var scale

    var body: some View {
        let availability = chat.availability(ofTab: tabID)
        let isOpen = tabID.map(chat.isOpen) ?? false
        Group {
            switch chat.layout {
            case .besideTerminal:
                toggleButton(isOpen: isOpen)
            case .inPlaceOfTerminal:
                segments(isOpen: isOpen)
            }
        }
        .disabled(!availability.isAvailable)
        .contentShape(Rectangle())
        .help(ChatPaneText.toggleHelp(
            availability: availability, isOpen: isOpen, keymap: keymap, bundle: bundle, locale: locale
        ))
    }

    private func toggleButton(isOpen: Bool) -> some View {
        Button {
            if let tabID {
                chat.toggle(tabID)
            }
        } label: {
            Image(systemName: SymbolName.chatToggle)
                .uiFont(Typography.terminalNewTab)
        }
        .buttonStyle(IconButtonStyle(surface: .panel, isOn: isOpen))
        .takesFirstClick()
        .accessibilityLabel(Text(verbatim: ChatPaneText.title(bundle: bundle, locale: locale)))
        .accessibilityAddTraits(isOpen ? .isSelected : [])
    }

    private func segments(isOpen: Bool) -> some View {
        HStack(spacing: 0) {
            segment(
                title: ChatPaneText.terminalSegment(bundle: bundle, locale: locale),
                symbol: SymbolName.chatTerminalSegment, isSelected: !isOpen, showsChat: false
            )
            segment(
                title: ChatPaneText.title(bundle: bundle, locale: locale),
                symbol: SymbolName.chatToggle, isSelected: isOpen, showsChat: true
            )
        }
        .fixedSize()
    }

    private func segment(title: String, symbol: String, isSelected: Bool, showsChat: Bool) -> some View {
        Button {
            if let tabID {
                chat.show(chat: showsChat, inTab: tabID)
            }
        } label: {
            HStack(spacing: scale.length(Layout.chatToggleSegmentSpacing)) {
                Image(systemName: symbol)
                    .accessibilityHidden(true)
                Text(verbatim: title)
                    .lineLimit(1)
            }
        }
        .buttonStyle(ChatSegmentButtonStyle(isSelected: isSelected))
        .takesFirstClick()
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }
}
