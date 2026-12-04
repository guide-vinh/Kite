import CoreKit
import Foundation

/// Each open Chat's composer (CHATSEND): made with the Chat, closed with it. It types into the tab's own session
/// through the terminal's Claude Code prompt path (`TerminalTabsViewModel+ClaudePrompt`), never another tab's.
extension TerminalChatViewModel {
    func composer(forTab id: UUID) -> ChatComposerViewModel? {
        composers[id]
    }

    func makeComposer(forTab id: UUID) -> ChatComposerViewModel {
        let terminal = terminal
        let sleep = services.composerSleep
        return ChatComposerViewModel(actions: .init(
            insert: { [weak terminal] text in
                await terminal?.pasteToSubmit(text, inTab: id, sleep: sleep) ?? .claudeNotRunning
            },
            press: { [weak terminal] key in
                await terminal?.pressInClaude(key, inTab: id) ?? false
            },
            sleep: services.composerSleep,
            saveImage: { [images = services.composerImages] data, format in
                try await images.save(data, format: format)
            }
        ))
    }
}
