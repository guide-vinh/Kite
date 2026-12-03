import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// The chat transcript reader on invented files in a temp folder: initial load, live appends, partial lines,
/// truncation, deletion, the size cap and content read by reference.
struct ClaudeChatTranscriptTailTests {
    private typealias L = ChatLines
    private static let logger = LoggerFactory(subsystem: "ProcessKitTests").logger(for: .processKit)
    /// Short, so the tests do not wait long for the coalesced reads.
    private static let coalesce: Duration = .milliseconds(20)

    private static func reader(_ sizes: ChatTranscriptReadSizes = .standard) -> ClaudeChatTranscriptTail {
        ClaudeChatTranscriptTail(logger: logger, sizes: sizes, coalesce: coalesce)
    }

    private static func append(_ text: String, to file: URL) throws {
        let handle = try FileHandle(forWritingTo: file)
        defer {
            // `try?`: closing after a write in a test; a failure would show in the read that follows.
            try? handle.close()
        }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(text.utf8))
    }

    private static func open(_ reader: ClaudeChatTranscriptTail, _ file: URL) async -> ChatEventLog {
        let log = ChatEventLog()
        await log.consume(reader.open(file))
        return log
    }

    @Test func aSmallFileLoadsAsOneResetThenFollowsAppends() async throws {
        let folder = try TemporaryDirectory()
        defer { folder.remove() }
        let file = folder.url.appending(path: "session.jsonl")
        try L.file([L.user("u1", parent: nil, content: "Hello")]).write(to: file)
        let reader = Self.reader()
        let log = await Self.open(reader, file)
        let first = await log.waitFor(count: 1)
        #expect(first == [.delta(ChatTranscriptDelta(
            inserted: [ChatItem(id: "user:u1", kind: .userPrompt(text: "Hello", images: []))], reset: true
        ))])
        try Self.append(L.assistant("a1", parent: "u1", message: "m", block: L.text("Hi")) + "\n", to: file)
        let second = await log.waitFor(count: 2)
        #expect(second.last == .delta(ChatTranscriptDelta(
            inserted: [ChatItem(id: "text:a1:0", kind: .assistantText(markdown: "Hi"))]
        )))
        await reader.close()
        #expect(await log.waitForEnd())
    }

    @Test func aLineWrittenInTwoPartsIsReadOnce() async throws {
        let folder = try TemporaryDirectory()
        defer { folder.remove() }
        let file = folder.url.appending(path: "session.jsonl")
        try Data().write(to: file)
        let reader = Self.reader()
        let log = await Self.open(reader, file)
        _ = await log.waitFor(count: 1)
        let line = L.user("u1", parent: nil, content: "Split across two writes") + "\n"
        let middle = line.index(line.startIndex, offsetBy: line.count / 2)
        try Self.append(String(line[..<middle]), to: file)
        try await Task.sleep(for: Self.coalesce * 5)
        try Self.append(String(line[middle...]), to: file)
        let events = await log.waitFor(count: 2)
        #expect(events.count == 2)
        #expect(events.last == .delta(ChatTranscriptDelta(
            inserted: [ChatItem(id: "user:u1", kind: .userPrompt(text: "Split across two writes", images: []))]
        )))
        await reader.close()
    }

    @Test func aTruncatedFileIsReloaded() async throws {
        let folder = try TemporaryDirectory()
        defer { folder.remove() }
        let file = folder.url.appending(path: "session.jsonl")
        try L.file([L.user("u1", parent: nil, content: "One"), L.user("u2", parent: "u1", content: "Two")])
            .write(to: file)
        let reader = Self.reader()
        let log = await Self.open(reader, file)
        _ = await log.waitFor(count: 1)
        let handle = try FileHandle(forWritingTo: file)
        try handle.truncate(atOffset: 0)
        try handle.write(contentsOf: L.file([L.user("u9", parent: nil, content: "New")]))
        try handle.close()
        #expect(await log.waitForItems(["user:u9"]) == ["user:u9"])
        #expect(await log.deltas.dropFirst().contains { $0.reset }, "reloaded, not appended")
        await reader.close()
    }

    @Test func aDeletedFileEndsTheStream() async throws {
        let folder = try TemporaryDirectory()
        defer { folder.remove() }
        let file = folder.url.appending(path: "session.jsonl")
        try L.file([L.user("u1", parent: nil, content: "One")]).write(to: file)
        let reader = Self.reader()
        let log = await Self.open(reader, file)
        _ = await log.waitFor(count: 1)
        try FileManager.default.removeItem(at: file)
        #expect(await log.waitForEnd())
        #expect(await log.events.last == .fileRemoved)
    }

    @Test func aMissingFileFails() async throws {
        let folder = try TemporaryDirectory()
        defer { folder.remove() }
        let file = folder.url.appending(path: "missing.jsonl")
        let log = await Self.open(Self.reader(), file)
        #expect(await log.waitForEnd())
        #expect(await log.events == [.failed(.notFound(path: file.path(percentEncoded: false)))])
    }

    /// A transcript that is a symbolic link is not followed, even to a readable file: the reader fails, readably.
    @Test func aTranscriptThatIsALinkIsNotFollowed() async throws {
        let folder = try TemporaryDirectory()
        defer { folder.remove() }
        let elsewhere = folder.url.appending(path: "elsewhere.txt")
        try L.file([L.user("u1", parent: nil, content: "Not a transcript")]).write(to: elsewhere)
        let file = folder.url.appending(path: "session.jsonl")
        try FileManager.default.createSymbolicLink(at: file, withDestinationURL: elsewhere)
        let log = await Self.open(Self.reader(), file)
        #expect(await log.waitForEnd())
        #expect(await log.events == [.failed(.unreadable(path: file.path(percentEncoded: false)))])
    }

    @Test func aBigFileLoadsItsTailFirstThenUpToTheCapFromALineStart() async throws {
        let folder = try TemporaryDirectory()
        defer { folder.remove() }
        let file = folder.url.appending(path: "session.jsonl")
        let texts = (0 ..< 60).map { L.user("u\($0)", parent: $0 == 0 ? nil : "u\($0 - 1)", content: "Prompt \($0)") }
        let data = L.file(texts)
        try data.write(to: file)
        let sizes = ChatTranscriptReadSizes(initialTailBytes: 1000, maxBytes: 4000, chunkBytes: 333)
        let log = await Self.open(Self.reader(sizes), file)
        let deltas = await log.waitFor(count: 2).compactMap { event -> ChatTranscriptDelta? in
            if case let .delta(delta) = event {
                delta
            } else {
                nil
            }
        }
        try #require(deltas.count == 2)
        let lineStarts = L.lines(texts).map(\.offset)
        for (delta, window) in zip(deltas, [1000, 4000]) {
            let start = try #require(delta.truncatedBeforeOffset)
            #expect(lineStarts.contains(start), "starts at a line boundary")
            #expect(start >= data.count - window)
            #expect(start - (data.count - window) < texts[0].utf8.count + 1, "the first whole line after the cut")
            let index = try #require(lineStarts.firstIndex(of: start))
            #expect(delta.inserted.first?.id == "user:u\(index)")
            #expect(delta.inserted.last?.id == "user:u59")
            #expect(delta.reset)
        }
        #expect(deltas[1].inserted.count > deltas[0].inserted.count)
        #expect(deltas[1].inserted.suffix(deltas[0].inserted.count) == deltas[0].inserted[...], "ids stay the same")
    }

    @Test func aCutExactlyAtALineStartKeepsThatLine() async throws {
        let folder = try TemporaryDirectory()
        defer { folder.remove() }
        let file = folder.url.appending(path: "session.jsonl")
        let texts = (0 ..< 4).map { L.user("u\($0)", parent: nil, content: "P\($0)") }
        let data = L.file(texts)
        try data.write(to: file)
        let lastTwo = data.count - L.lines(texts)[2].offset
        let sizes = ChatTranscriptReadSizes(initialTailBytes: lastTwo, maxBytes: lastTwo, chunkBytes: 7)
        let log = await Self.open(Self.reader(sizes), file)
        let events = await log.waitFor(count: 1)
        guard case let .delta(delta) = events.first else {
            Issue.record("no delta")
            return
        }
        #expect(delta.inserted.map(\.id) == ["user:u2", "user:u3"])
        #expect(delta.truncatedBeforeOffset == L.lines(texts)[2].offset)
    }

    @Test func imagesAndToolResultsAreReadByReference() async throws {
        let folder = try TemporaryDirectory()
        defer { folder.remove() }
        let file = folder.url.appending(path: "session.jsonl")
        let long = (1 ... 50).map { "output line \($0)" }.joined(separator: "\n")
        try L.file([
            L.user(
                "u1",
                parent: nil,
                content: [L.text("See [Image #1]"), L.image(L.pngBase64, mediaType: "image/png")]
            ),
            L.assistant("a1", parent: "u1", message: "m", block: L.toolUse("toolu_1", name: "Bash", input: [
                "command": "make lint", "description": "Lint the sources/tests",
            ])),
            L.user("u2", parent: "a1", content: [
                L.toolResult("toolu_1", content: [L.text(long), L.image(L.jpegBase64, mediaType: "image/jpeg")]),
            ]),
        ]).write(to: file)
        let reader = Self.reader()
        let log = await Self.open(reader, file)
        _ = await log.waitFor(count: 1)
        let items = await log.deltas.first?.inserted ?? []
        guard case let .userPrompt(_, pasted) = items.first?.kind, case let .toolCall(call) = items.last?.kind,
              let resultRef = call.resultRef, let inputRef = call.inputRef, let pastedImage = pasted.first,
              let resultImage = call.images.first
        else {
            Issue.record("unexpected items \(items)")
            return
        }
        #expect(try await reader.imageData(pastedImage) == #require(Data(base64Encoded: L.pngBase64)))
        #expect(try await reader.imageData(resultImage) == #require(Data(base64Encoded: L.jpegBase64)))
        #expect(try await reader.toolResultText(resultRef) == long)
        #expect(try await reader.toolInputText(inputRef) == """
        {
          "command" : "make lint",
          "description" : "Lint the sources/tests"
        }
        """)
        await #expect(throws: ChatTranscriptError.contentUnavailable) { try await reader.toolInputText(resultRef) }
        let wrong = ChatContentRef(lineOffset: 0, lineLength: resultRef.lineLength, blockPath: [0])
        await #expect(throws: ChatTranscriptError.contentUnavailable) { try await reader.toolResultText(wrong) }
        await reader.close()
        await #expect(throws: ChatTranscriptError.contentUnavailable) { try await reader.imageData(pastedImage) }
    }
}
