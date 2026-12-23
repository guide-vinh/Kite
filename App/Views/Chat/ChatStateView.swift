import SwiftUI

/// The Chat view's empty and error states (CHATVIEW, design §2), centred: a symbol, a title, a message, the folders
/// looked in (home shown as `~`) and the actions the state offers. In a pane too short for it (a waiting image made the
/// composer taller) it scrolls, so the composer under it stays inside the pane (TREEMOVE B3a, h2-chat).
struct ChatStateView: View {
    let state: ChatViewState
    /// The folder shown as `~` (`ChatServices.home`).
    let home: URL
    let chooseFolder: (() -> Void)?
    let showTerminal: (() -> Void)?

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        ViewThatFits(in: .vertical) {
            content.frame(maxHeight: .infinity)
            ScrollView(.vertical) { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var content: some View {
        let text = ChatStateText(state: state, home: home, bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        return VStack(spacing: scale.length(Layout.chatStateSpacing)) {
            if state == .locating {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: text.symbol)
                    .uiFont(Typography.chatStateTitle)
                    .foregroundStyle(palette.secondaryLabel)
                    .accessibilityHidden(true)
            }
            Text(verbatim: text.title)
                .uiFont(text.isPassive ? Typography.chatBody : Typography.chatStateTitle)
                .foregroundStyle(text.isPassive ? palette.secondaryLabel : palette.label)
            if let message = text.message {
                Text(verbatim: message)
                    .uiFont(Typography.chatBody)
                    .foregroundStyle(palette.secondaryLabel)
            }
            folders(text)
            actions(text)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: scale.length(Layout.chatStateMaxWidth))
        .padding(scale.length(Layout.chatStatePadding))
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private func folders(_ text: ChatStateText) -> some View {
        if !text.folders.isEmpty {
            VStack(spacing: scale.length(Layout.chatRowSpacing)) {
                Text(verbatim: ChatText.notFoundFolders(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
                    .uiFont(Typography.chatSecondary)
                    .foregroundStyle(palette.secondaryLabel)
                ForEach(text.folders, id: \.self) { folder in
                    Text(verbatim: folder)
                        .uiFont(Typography.chatSecondary)
                        .foregroundStyle(palette.label)
                        .textSelection(.enabled)
                }
            }
        }
    }

    @ViewBuilder private func actions(_ text: ChatStateText) -> some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        HStack(spacing: scale.length(Layout.chatStateSpacing)) {
            if text.offersChooseFolder, let chooseFolder {
                Button(ChatText.chooseFolder(bundle: bundle, locale: locale), action: chooseFolder)
            }
            if text.offersTerminal, let showTerminal {
                Button(ChatText.showInTerminal(bundle: bundle, locale: locale), action: showTerminal)
            }
        }
        .uiFont(Typography.chatBody)
    }
}
