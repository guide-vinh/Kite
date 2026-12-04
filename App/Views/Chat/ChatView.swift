import SwiftUI

/// The Chat view of a tab (CHATVIEW, design §5): its notices, the list with the "New messages" pill over its bottom,
/// and the live footer; or the empty or error state instead of the list; then the composer (CHATSEND), which types
/// into the tab's terminal session. The pane around it (header, toggle, maximize) belongs to whoever shows it.
struct ChatView: View {
    let chat: ChatViewModel
    /// The editor's code font (the terminal font family at the editor's size), for code, paths and diffs.
    let codeFont: Font
    /// "Choose Folder…" of the not-found state (sets the config folder override); nil hides the button.
    var chooseFolder: (() -> Void)?
    /// "Show in Terminal" of the empty states; nil hides the button.
    var showTerminal: (() -> Void)?
    /// The tab's composer; nil shows none (renders of the list alone).
    var composer: ChatComposerViewModel?
    /// The composer's waiting notice: shows the terminal and gives it the keyboard.
    var revealTerminal: () -> Void = {}

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 0) {
            if chat.state.showsItems {
                notices
                list
                if let working = chat.working {
                    ChatWorkingFooter(status: working)
                }
            } else {
                ChatStateView(
                    state: chat.state,
                    home: chat.services.home,
                    chooseFolder: chooseFolder,
                    showTerminal: showTerminal
                )
            }
            if let composer, showsComposer {
                ChatComposerView(composer: composer, chat: chat, showTerminal: revealTerminal)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.contentBackground)
    }

    @ViewBuilder private var notices: some View {
        if chat.state == .fileRemoved {
            ChatNoticeBar(
                text: ChatText.fileRemoved(bundle: bundle, locale: locale),
                symbol: SymbolName.chatFileRemoved
            )
        }
        switch chat.history {
        case .loadingEarlier:
            ChatNoticeBar(text: ChatText.loadingEarlier(bundle: bundle, locale: locale), symbol: SymbolName.chatNotice)
        case .truncated:
            ChatNoticeBar(text: ChatText.truncated(bundle: bundle, locale: locale), symbol: SymbolName.chatNotice)
        case nil:
            EmptyView()
        }
    }

    @ViewBuilder private var list: some View {
        if chat.items.isEmpty, chat.state == .showing {
            ChatStateView(state: .showing, home: chat.services.home, chooseFolder: nil, showTerminal: nil)
        } else {
            ChatListView(
                chat: chat,
                environment: ChatRowEnvironment(palette: palette, scale: scale, locale: locale, codeFont: codeFont),
                sequence: chat.listSequence,
                scrollRequest: chat.scrollToBottomRequest
            )
            .overlay(alignment: .bottom) {
                if chat.hasNewMessages {
                    ChatNewMessagesPill { chat.jumpToBottom() }
                        .padding(.bottom, scale.length(Layout.chatPillBottomInset))
                }
            }
        }
    }

    /// Not for a tab without Claude Code (nothing to type into) or a closed Chat.
    private var showsComposer: Bool {
        chat.composerActivity != .noSession
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }
}
