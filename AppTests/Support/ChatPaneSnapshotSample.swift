import AppKit
import CoreKit
import FileSystemKit
import Foundation
@testable import Kite
import os
import Testing

/// The invented workspace of `ChatPaneSnapshotTests` (CHATVIEW P4): a terminal panel with three fake tabs ("Lumen ·
/// claude" running Claude Code, "zsh", "Hub · claude"), each tab's Chat over a fake locator and reader feeding
/// `ChatSnapshotItems`, and the Chat settings over an in-memory store. Each scene opens (or not) the first tab's Chat
/// in its layout and sends its items.
@MainActor
final class ChatPaneSnapshotSample {
    let terminal: TerminalTabsViewModel
    let chat: TerminalChatViewModel
    private let reader = FakeChatTranscriptReader()
    private let items: ChatSnapshotItems
    private let scene: ChatPaneSnapshotTests.Scene
    private let fixture = TerminalTestFixture()

    /// - Parameter firstView: the first tab's session view (TERMTAB's render shows terminal output); a blank one
    ///   without it.
    init(scene: ChatPaneSnapshotTests.Scene, project: URL, firstView: NSView? = nil) async throws {
        self.scene = scene
        items = ChatSnapshotItems(project: project)
        try items.prepare(reader)
        let sessions = ["Lumen · claude", "zsh", "Hub · claude"].enumerated().map { index, title in
            guard index == 0, let firstView else {
                return FakeTerminalSession(title: title)
            }
            return FakeTerminalSession(title: title, view: firstView)
        }
        fixture.sessionProvider.queued = sessions
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        self.terminal = terminal
        await terminal.activate()
        await SnapshotSessions.openTabs(sessions.count, in: terminal)
        terminal.bellReduceMotion = { true }
        let agents = [0, 2].map { index in
            TerminalBusyTab(
                tabID: terminal.tabs[index].id, title: sessions[index].title, processNames: ["claude"],
                includesClaude: true, includesCodex: false
            )
        }
        terminal.noteForegroundActivity(agents)
        chat = Self.makeChat(
            scene: scene,
            terminal: terminal,
            store: fixture.settings,
            reader: reader,
            project: project
        )
        chat.agentProcess = { _ in AgentProcessIdentity(pid: 4242, startedAt: .distantPast, kind: .claude) }
        chat.workingFolder = { _ in project }
        chat.settings.layout = scene.layout
        try await open()
    }

    /// The scene's last change once the window is up (the pane's width is known only then).
    func settle() async {
        guard let open = chat.chat(forTab: terminal.tabs[0].id) else {
            return
        }
        await open.linkTask?.value
        _ = await Poll.until { !open.images.states.values.contains(.loading) }
    }

    func close() {
        chat.closeAll()
        terminal.terminateAll()
    }

    private func open() async throws {
        let first = terminal.tabs[0].id
        switch scene {
        case .disabled:
            terminal.select(id: terminal.tabs[1].id) // A shell tab: the toggle is off with its hint.
            return
        case .closed, .closedInPlace:
            return
        default:
            break
        }
        await chat.open(first)?.value
        let open = try #require(chat.chat(forTab: first))
        if scene == .maximized {
            chat.toggleMaximized(first)
        }
        guard open.state == .showing else {
            return
        }
        _ = await Poll.until { self.reader.isStreaming }
        let before = open.listSequence
        reader.send(.delta(ChatTranscriptDelta(inserted: items.conversation, reset: true, title: "Gauge clipping")))
        _ = await Poll.until { open.listSequence != before }
        await open.refresh(facts: AgentSessionFacts(status: .working, currentTool: "Bash"))?.value
        if scene == .removed {
            reader.send(.fileRemoved)
            _ = await Poll.until { open.state == .fileRemoved }
        }
    }

    private static func makeChat(
        scene: ChatPaneSnapshotTests.Scene, terminal: TerminalTabsViewModel, store: any SettingsStore,
        reader: FakeChatTranscriptReader, project: URL
    ) -> TerminalChatViewModel {
        let home = ChatSnapshotSample.home
        let match = ClaudeSessionMatch(
            configFolder: home.appending(path: ".claude", directoryHint: .isDirectory), sessionID: "4f1c",
            workingDirectory: project.path(percentEncoded: false)
        )
        let location: ClaudeSessionLocation = scene == .notFound
            ? .notFound(foldersSearched: [
                home.appending(path: "Library/Claude Work", directoryHint: .isDirectory),
                home.appending(path: ".claude", directoryHint: .isDirectory),
            ])
            : .located(match, transcript: home.appending(path: ".claude/projects/-lumen/4f1c.jsonl"))
        let views = ChatViewModelFactory(services: ChatServices(
            makeReader: { reader }, locator: FakeClaudeSessionLocator(location),
            imageData: ImageIOImageDataDecoder(), imageFiles: ImageIOImageFileLoader(),
            isFile: { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true },
            pasteboard: FakePasteboardWriter(), logger: Logger(subsystem: "kite.tests", category: "ChatPaneSnapshot"),
            home: home
        ))
        let settings = ChatSettingsViewModel(store: store, picker: FakeFolderPicker(), home: home)
        return TerminalChatViewModel(terminal: terminal, services: WorkspaceChatServices(
            views: views, facts: FakeAgentSessionFactsReader(), settings: settings,
            composerImages: FakeChatImageStore(), sleep: { _ in try await Task.sleep(for: .seconds(3600)) }
        ))
    }
}
