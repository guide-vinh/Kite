import CoreKit
import FileSystemKit
import Foundation
import os
import ProcessKit

/// The Chat view's services (CHATVIEW): a new transcript reader per open view, the shared Claude session locator
/// (under tests and renders the one that looks nowhere, `NoClaudeSessionLocator`), ImageIO decoders and a file check.
extension AppEnvironment {
    /// The Chat view models' factory, the app's Chat settings (Choose…'s panel shows hidden folders, so `~/.claude`
    /// can be picked) and what every workspace's panes get (the factory, the facts reader they poll, the settings).
    static func chat(
        locator: any ClaudeSessionLocating, facts: any AgentSessionFactsReading, store: any SettingsStore,
        loggerFactory: LoggerFactory
    ) -> (ChatViewModelFactory, ChatSettingsViewModel, WorkspaceChatServices) {
        let views = chatViews(
            locator: locator, readerLogger: loggerFactory.logger(for: .processKit),
            logger: loggerFactory.logger(for: .app)
        )
        let home = FileManager.default.homeDirectoryForCurrentUser
        let settings = ChatSettingsViewModel(
            store: store, picker: OpenPanelFolderPicker.claudeConfigFolder { home }, home: home
        )
        return (views, settings, WorkspaceChatServices(views: views, facts: facts, settings: settings))
    }

    static func chatViews(
        locator: any ClaudeSessionLocating, readerLogger: Logger, logger: Logger
    ) -> ChatViewModelFactory {
        ChatViewModelFactory(services: ChatServices(
            makeReader: { ClaudeChatTranscriptTail(logger: readerLogger) },
            locator: locator,
            imageData: ImageIOImageDataDecoder(),
            imageFiles: ImageIOImageFileLoader(),
            isFile: { url in
                // `try?`: a path whose status cannot be read is not a file to link.
                (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
            },
            pasteboard: GeneralPasteboardWriter(),
            logger: logger
        ))
    }
}
