import CoreKit
import Foundation
@testable import Kite
import os

/// A Chat view model over fakes: a reader per open (the last one made is `reader`), a locator with a preset answer,
/// fake image decoders, a fake pasteboard and an invented working folder whose files are listed in `files`.
@MainActor
final class ChatViewModelFixture {
    static let folder = URL(filePath: "/work/demo", directoryHint: .isDirectory)
    static let transcript = URL(filePath: "/config/projects/-work-demo/s1.jsonl")
    static let process = AgentProcessIdentity(
        pid: 4242,
        startedAt: Date(timeIntervalSince1970: 1_800_000_000),
        kind: .claude
    )
    static let match = ClaudeSessionMatch(
        configFolder: URL(filePath: "/config", directoryHint: .isDirectory), sessionID: "s1",
        workingDirectory: "/work/demo"
    )

    let locator: FakeClaudeSessionLocator
    let decoder: FakeImageDataDecoder
    let imageFiles: FakeImageFileLoader
    let pasteboard: FakePasteboardWriter
    let files: OSAllocatedUnfairLock<Set<String>>
    private let readers: OSAllocatedUnfairLock<[FakeChatTranscriptReader]>
    var process: AgentProcessIdentity? = ChatViewModelFixture.process
    let chat: ChatViewModel

    init(
        location: ClaudeSessionLocation = .located(
            ChatViewModelFixture.match,
            transcript: ChatViewModelFixture.transcript
        ),
        files: Set<String> = []
    ) {
        let locator = FakeClaudeSessionLocator(location)
        let decoder = FakeImageDataDecoder()
        let imageFiles = FakeImageFileLoader()
        let pasteboard = FakePasteboardWriter()
        let fileSet = OSAllocatedUnfairLock(initialState: files)
        let readers = OSAllocatedUnfairLock(initialState: [FakeChatTranscriptReader]())
        self.locator = locator
        self.decoder = decoder
        self.imageFiles = imageFiles
        self.pasteboard = pasteboard
        self.files = fileSet
        self.readers = readers
        chat = ChatViewModel(services: ChatServices(
            makeReader: {
                let reader = FakeChatTranscriptReader()
                readers.withLock { $0.append(reader) }
                return reader
            },
            locator: locator, imageData: decoder, imageFiles: imageFiles,
            isFile: { url in fileSet.withLock { $0.contains(url.path(percentEncoded: false)) } },
            pasteboard: pasteboard,
            logger: Logger(subsystem: "kite.tests", category: "Chat")
        ))
    }

    var reader: FakeChatTranscriptReader? {
        readers.withLock(\.last)
    }

    var readerCount: Int {
        readers.withLock(\.count)
    }

    var source: ChatTabSource {
        ChatTabSource(agentProcess: { [weak self] in self?.process }, workingFolder: { Self.folder })
    }

    /// Opens the view and waits until the reader streams.
    func openAndStream() async -> Bool {
        await chat.open(for: source).value
        return await Poll.until { self.reader?.isStreaming == true }
    }

    /// Sends `delta` and waits until the view model applied it (its journal moved).
    func send(_ delta: ChatTranscriptDelta) async -> Bool {
        let before = chat.listSequence
        reader?.send(.delta(delta))
        return await Poll.until { self.chat.listSequence != before || delta.isEmpty }
    }

    static func user(_ id: String, _ text: String = "Hello") -> ChatItem {
        ChatItem(id: id, kind: .userPrompt(text: text, images: []))
    }

    static func text(_ id: String, _ markdown: String) -> ChatItem {
        ChatItem(id: id, kind: .assistantText(markdown: markdown))
    }

    static func ref(_ offset: Int, _ path: [Int] = [0]) -> ChatContentRef {
        ChatContentRef(lineOffset: offset, lineLength: 10, blockPath: path)
    }
}
