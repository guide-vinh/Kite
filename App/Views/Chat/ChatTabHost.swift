import AppKit
import SwiftUI

/// One terminal tab's area with its Chat (CHATVIEW, design §9), placed by `ChatPanePlacement`: closed, the terminal
/// alone; beside the terminal (B), the pane on the trailing side with the terminal narrowed beside it, or covering the
/// whole area when maximized or too narrow; in place of the terminal (A), Chat between a line under the tab bar and
/// its footer over the whole area.
/// The terminal stays in the view hierarchy throughout (its session and view are never recreated).
///
/// Keyboard: opening the Chat gives its composer the keyboard (CHATSEND); closing the pane beside the terminal leaves
/// the keyboard where it is. When Chat comes to cover the selected tab's terminal (A, or maximizing), the terminal
/// gives the keyboard up, so nothing typed goes to a hidden program; when the terminal shows again it gets the keyboard
/// back.
struct ChatTabHost<Terminal: View>: View {
    let chat: TerminalChatViewModel
    let tab: TerminalTab
    let isSelected: Bool
    @ViewBuilder let terminal: Terminal

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale

    var body: some View {
        GeometryReader { geometry in
            let open = chat.chat(forTab: tab.id)
            let placement = ChatPanePlacement(
                layout: chat.layout, isOpen: open != nil, isMaximized: chat.isMaximized(tab.id),
                width: geometry.size.width, minimumWidth: scale.length(Layout.chatPaneMinWidth)
            )
            ZStack(alignment: .trailing) {
                terminal
                    .frame(width: placement.terminalWidth)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityHidden(placement.coversTerminal)
                if let open {
                    content(open, placement: placement)
                        .frame(width: placement.chatWidth)
                }
            }
            .onChange(of: placement.coversTerminal) { _, covers in
                moveKeyboard(terminalCovered: covers)
            }
        }
    }

    @ViewBuilder private func content(_ open: ChatViewModel, placement: ChatPanePlacement) -> some View {
        let view = ChatView(
            chat: open, codeFont: codeFont,
            chooseFolder: { chat.chooseFolder(forTab: tab.id) },
            showTerminal: { chat.showTerminal(tab.id) },
            composer: chat.composer(forTab: tab.id),
            revealTerminal: revealTerminal
        )
        if placement.showsPaneHeader {
            HStack(spacing: 0) {
                if !placement.coversTerminal {
                    Rectangle()
                        .fill(palette.separator)
                        .frame(width: Layout.chatPaneDivider)
                }
                VStack(spacing: 0) {
                    ChatPaneHeader(
                        chat: open, isMaximized: chat.isMaximized(tab.id),
                        canMaximize: !placement.coversTerminal || chat.isMaximized(tab.id),
                        onMaximize: { chat.toggleMaximized(tab.id) },
                        onClose: { chat.close(tab.id) }
                    )
                    Rectangle()
                        .fill(palette.separator)
                        .frame(height: Layout.chatPaneDivider)
                    view
                }
            }
            .background(palette.contentBackground)
        } else {
            VStack(spacing: 0) {
                Rectangle() // As B's line under its header: the list does not start flush under the tab bar.
                    .fill(palette.separator)
                    .frame(height: Layout.chatPaneDivider)
                view
                    .padding(.top, scale.length(Layout.chatInPlaceTopInset))
                Rectangle()
                    .fill(palette.separator)
                    .frame(height: Layout.chatPaneDivider)
                ChatInPlaceFooter()
            }
            .background(palette.contentBackground)
        }
    }

    /// The editor's font at the editor's size in the terminal font family, as the Markdown preview uses.
    private var codeFont: Font {
        let appearance = chat.terminal.appearance
        let size = appearance.editorFontSize
        let font = appearance.terminalFontName.flatMap { NSFont(name: $0, size: size) }
            ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        return Font(font)
    }

    /// The composer's waiting notice (CHATSEND): the terminal shows, then takes the keyboard once laid out again.
    private func revealTerminal() {
        chat.revealTerminal(tab.id)
        Task { @MainActor [weak view = tab.hostedView] in
            guard let view, let window = view.window, !view.isHiddenOrHasHiddenAncestor else {
                return
            }
            window.makeFirstResponder(view)
        }
    }

    /// Covered: the selected tab's terminal gives up the keyboard if it has it. Shown again: it takes the keyboard.
    private func moveKeyboard(terminalCovered: Bool) {
        guard isSelected, let view = tab.hostedView, let window = view.window else {
            return
        }
        if terminalCovered {
            if let responder = window.firstResponder as? NSView, responder.isDescendant(of: view) {
                window.makeFirstResponder(nil)
            }
        } else if !view.isHiddenOrHasHiddenAncestor {
            window.makeFirstResponder(view)
        }
    }
}
