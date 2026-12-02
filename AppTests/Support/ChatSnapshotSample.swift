import AppKit
import CoreKit
import FileSystemKit
import Foundation
@testable import Kite
import os

/// The invented session of `ChatSnapshotTests`: a Chat view model over a fake reader and locator, real ImageIO
/// decoders, and a temporary project holding the files its rows link to (`Sources/Widgets/GaugeView.swift`,
/// `renders/gauge-after.png`). Each scene sends its items (`ChatSnapshotItems`) and prepares its state.
@MainActor
final class ChatSnapshotSample {
    let chat: ChatViewModel
    let reader: FakeChatTranscriptReader
    private let scene: ChatSnapshotTests.Scene
    private let items: ChatSnapshotItems
    /// The invented user's home: the not-found state shows its folders with `~` (Lead note d).
    static let home = URL(filePath: "/Users/sample", directoryHint: .isDirectory)

    init(scene: ChatSnapshotTests.Scene, project: URL) async throws {
        self.scene = scene
        items = ChatSnapshotItems(project: project)
        let match = ClaudeSessionMatch(
            configFolder: URL(filePath: "/Users/sample/.claude", directoryHint: .isDirectory), sessionID: "4f1c",
            workingDirectory: project.path(percentEncoded: false)
        )
        let transcript = URL(filePath: "/Users/sample/.claude/projects/-lumen/4f1c.jsonl")
        let locator = FakeClaudeSessionLocator(Self.location(for: scene, match: match, transcript: transcript))
        let reader = FakeChatTranscriptReader()
        self.reader = reader
        chat = ChatViewModel(services: ChatServices(
            makeReader: { reader }, locator: locator, imageData: ImageIOImageDataDecoder(),
            imageFiles: ImageIOImageFileLoader(),
            isFile: { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true },
            pasteboard: FakePasteboardWriter(), logger: Logger(subsystem: "kite.tests", category: "ChatSnapshot"),
            home: Self.home
        ))
        try items.prepare(reader)
        let kind: AgentToolKind = scene == .notAgent ? .codex : .claude
        let process = AgentProcessIdentity(pid: 4242, startedAt: .distantPast, kind: kind)
        await chat.open(for: ChatTabSource(agentProcess: { process }, workingFolder: { project })).value
        if chat.state == .showing {
            _ = await Poll.until { reader.isStreaming }
            await send()
        }
    }

    /// Waits for links and thumbnails, then makes the scene's last change (the pill needs the list scrolled up).
    func settle(in window: NSWindow) async {
        await chat.linkTask?.value
        _ = await Poll.until {
            !self.chat.images.states.values.contains(.loading)
        }
        guard scene == .pill, let scroll = Self.scrollView(in: window.contentView) else {
            return
        }
        scroll.contentView.scroll(to: .zero)
        scroll.reflectScrolledClipView(scroll.contentView)
        _ = await Poll.until { !self.chat.isAtBottom }
        reader.send(.delta(ChatTranscriptDelta(inserted: [items.lateText])))
        _ = await Poll.until { self.chat.hasNewMessages }
    }

    private func send() async {
        switch scene {
        case .conversation, .pill:
            await deliver(ChatTranscriptDelta(inserted: items.conversation, reset: true, title: "Gauge clipping"))
            chat.refresh(facts: AgentSessionFacts(status: .working, currentTool: "Bash"))
            chat.toggleExpanded(items.editID)
        case .expanded:
            await deliver(ChatTranscriptDelta(inserted: items.tools, reset: true))
            await chat.toggleExpanded(items.inputID)?.value
            chat.toggleExpanded(items.previewID)
            chat.toggleExpanded(items.fullID)
            await chat.showFullResult(items.fullID)?.value
        case .notes:
            await deliver(ChatTranscriptDelta(inserted: [items.notes[0]], reset: true, truncatedBeforeOffset: 9))
            await deliver(ChatTranscriptDelta(inserted: items.notes, reset: true, truncatedBeforeOffset: 9))
            chat.toggleExpanded(items.compactionID)
        case .removed:
            await deliver(ChatTranscriptDelta(inserted: Array(items.conversation.prefix(4)), reset: true))
            reader.send(.fileRemoved)
            _ = await Poll.until { self.chat.state == .fileRemoved }
        case .failed:
            reader.send(.failed(.permissionDenied(path: "/Users/sample/.claude/projects/-lumen/4f1c.jsonl")))
            _ = await Poll.until { self.chat.state != .showing }
        case .empty:
            await deliver(ChatTranscriptDelta(reset: true))
        case .notFound, .notAgent, .missing:
            break
        }
    }

    private func deliver(_ delta: ChatTranscriptDelta) async {
        let before = chat.listSequence
        reader.send(.delta(delta))
        _ = await Poll.until { self.chat.listSequence != before }
    }

    private static func location(
        for scene: ChatSnapshotTests.Scene, match: ClaudeSessionMatch, transcript: URL
    ) -> ClaudeSessionLocation {
        switch scene {
        case .notFound:
            .notFound(foldersSearched: [
                URL(filePath: "/Users/sample/Library/Claude Work", directoryHint: .isDirectory),
                URL(filePath: "/Users/sample/.claude", directoryHint: .isDirectory),
            ])
        case .missing:
            .transcriptMissing(match)
        default:
            .located(match, transcript: transcript)
        }
    }

    private static func scrollView(in view: NSView?) -> NSScrollView? {
        guard let view else {
            return nil
        }
        if let scroll = view as? NSScrollView, scroll.documentView is ChatTableView {
            return scroll
        }
        return view.subviews.lazy.compactMap { scrollView(in: $0) }.first
    }

    /// A temporary project with the files the sample's rows name.
    static func makeProject() throws -> URL {
        let project = FileManager.default.temporaryDirectory
            .appending(path: "kite-chat-render-\(UUID().uuidString)/Lumen", directoryHint: .isDirectory)
        let sources = project.appending(path: "Sources/Widgets", directoryHint: .isDirectory)
        let renders = project.appending(path: "renders", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: renders, withIntermediateDirectories: true)
        try Data("struct GaugeView {}\n".utf8).write(to: sources.appending(path: "GaugeView.swift"))
        try ChatSnapshotImages.gauge(width: 360, height: 240, fixed: true)
            .write(to: renders.appending(path: "gauge-after.png"))
        return project
    }
}
