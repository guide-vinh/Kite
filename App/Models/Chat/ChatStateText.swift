import Foundation

/// What a Chat empty or error state says and offers (CHATVIEW, design §2). Pure.
struct ChatStateText: Equatable {
    let symbol: String
    let title: String
    let message: String?
    /// The folders looked in, home abbreviated to `~`.
    let folders: [String]
    let offersChooseFolder: Bool
    let offersTerminal: Bool
    /// A passing state (looking, no messages yet): its title reads as a quiet line, not a heading.
    let isPassive: Bool

    /// - Parameter home: the folder shown as `~` in the folders looked in.
    init(state: ChatViewState, home: URL, bundle: Bundle = .main, locale: Locale = .current) {
        var symbol = SymbolName.chatNotFound
        var message: String?
        var folders: [String] = []
        var offersChooseFolder = false
        var offersTerminal = true
        let title: String
        switch state {
        case .closed, .locating:
            title = ChatText.locating(bundle: bundle, locale: locale)
            offersTerminal = false
        case .showing:
            title = ChatText.empty(bundle: bundle, locale: locale)
            offersTerminal = false
        case .notAgentTab:
            title = ChatText.notAgentTabTitle(bundle: bundle, locale: locale)
            message = ChatText.notAgentTabMessage(bundle: bundle, locale: locale)
        case let .notFound(searched):
            title = ChatText.notFoundTitle(bundle: bundle, locale: locale)
            folders = searched.map { ChatHomePath.abbreviate($0, home: home) }
            offersChooseFolder = true
        case .transcriptMissing, .fileRemoved:
            symbol = SymbolName.chatFileRemoved
            title = ChatText.missingTitle(bundle: bundle, locale: locale)
            message = ChatText.missingMessage(bundle: bundle, locale: locale)
        case let .failed(error):
            symbol = SymbolName.chatApiError
            title = ChatText.failedTitle(bundle: bundle, locale: locale)
            message = error.message(locale: locale) { ChatHomePath.abbreviate($0, home: home) }
        }
        self.symbol = symbol
        self.title = title
        self.message = message
        self.folders = folders
        self.offersChooseFolder = offersChooseFolder
        self.offersTerminal = offersTerminal
        isPassive = [.closed, .locating, .showing].contains(state)
    }
}
