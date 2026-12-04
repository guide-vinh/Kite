import CoreKit
import Foundation
@testable import Kite
import os

/// A workspace's tabs with Chat over fakes (CHATVIEW P4): two tabs, the first running Claude Code (pid 4242, seen by
/// the probe round), the second a shell; Chat services with a fake locator, a fake reader per open, a fake facts reader
/// and a Chat settings model over the fixture's store with a fake folder panel. The poll sleeps `pollSleep` (tests
/// pass a short or a never-ending sleep).
@MainActor
final class TerminalChatFixture {
    static let process = ChatViewModelFixture.process
    static let home = URL(filePath: "/Users/sample", directoryHint: .isDirectory)

    let tabs: TerminalTestFixture
    let terminal: TerminalTabsViewModel
    let sessions: [FakeTerminalSession]
    let locator = FakeClaudeSessionLocator(
        .located(ChatViewModelFixture.match, transcript: ChatViewModelFixture.transcript)
    )
    let facts = FakeAgentSessionFactsReader()
    /// The composer's pasted images (CHATIMAGE).
    let images = FakeChatImageStore()
    let picker = FakeFolderPicker()
    let settings: ChatSettingsViewModel
    let chat: TerminalChatViewModel
    private let readers = OSAllocatedUnfairLock(initialState: [FakeChatTranscriptReader]())

    init(pollSleep: @escaping @Sendable (Duration) async throws -> Void = { _ in
        try await Task.sleep(for: .seconds(3600))
    }) async {
        tabs = TerminalTestFixture()
        sessions = [FakeTerminalSession(title: "claude"), FakeTerminalSession(title: "zsh")]
        tabs.sessionProvider.queued = sessions
        await tabs.loader.load()
        terminal = tabs.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(2, in: terminal)
        sessions[0].agentProcessResult = Self.process
        sessions[0].answersInsertWithOutput = true
        settings = ChatSettingsViewModel(store: tabs.settings, picker: picker, home: Self.home)
        let readers = readers
        let views = ChatViewModelFactory(services: ChatServices(
            makeReader: {
                let reader = FakeChatTranscriptReader()
                readers.withLock { $0.append(reader) }
                return reader
            },
            locator: locator, imageData: FakeImageDataDecoder(), imageFiles: FakeImageFileLoader(),
            isFile: { _ in false }, pasteboard: FakePasteboardWriter(),
            logger: Logger(subsystem: "kite.tests", category: "TerminalChat"), home: Self.home
        ))
        chat = TerminalChatViewModel(terminal: terminal, services: WorkspaceChatServices(
            views: views, facts: facts, settings: settings, composerImages: images,
            pollInterval: .milliseconds(1), sleep: pollSleep
        ))
        terminal.onTabClosed = { [weak chat] id in chat?.tabClosed(id) }
        markClaude(true)
    }

    var claudeTab: UUID {
        terminal.tabs[0].id
    }

    var shellTab: UUID {
        terminal.tabs[1].id
    }

    var readerCount: Int {
        readers.withLock(\.count)
    }

    var lastReader: FakeChatTranscriptReader? {
        readers.withLock(\.last)
    }

    /// The probe round: the first tab runs Claude Code (or nothing).
    func markClaude(_ running: Bool) {
        let tab = terminal.tabs[0]
        terminal.noteForegroundActivity(running ? [TerminalBusyTab(
            tabID: tab.id, title: tab.title, processNames: ["claude"], includesClaude: true, includesCodex: false
        )] : [])
    }

    /// Opens the Claude tab's Chat and waits until its reader streams.
    func openClaudeChat() async -> ChatViewModel? {
        await chat.open(claudeTab)?.value
        _ = await Poll.until { self.lastReader?.isStreaming == true }
        return chat.chat(forTab: claudeTab)
    }
}
