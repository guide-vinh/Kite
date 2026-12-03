import CoreKit
import Foundation
@testable import Kite
import Testing

/// The Chat view's pure helpers: paths, links, tool rows, diffs, thumbnails, the journal and the states' texts.
struct ChatPresentationTests {
    private static let folder = URL(filePath: "/work/demo", directoryHint: .isDirectory)
    private static let resolver = ChatFileLinkResolver(workingFolder: folder) { url in
        ["/work/demo/Sources/A.swift", "/work/demo/My File.swift"].contains(url.path(percentEncoded: false))
    }

    @Test(arguments: [
        ("Sources/A.swift", "Sources/A.swift", nil),
        ("Sources/A.swift:48", "Sources/A.swift", 48),
        ("Sources/A.swift:48:7", "Sources/A.swift", 48),
        ("/work/demo/Sources/A.swift:3", "/work/demo/Sources/A.swift", 3),
        ("file:///work/demo/My%20File.swift", "/work/demo/My File.swift", nil),
    ] as [(String, String, Int?)])
    func pathReferencesSplitTheirLine(text: String, path: String, line: Int?) {
        #expect(ChatPathReference(text) == ChatPathReference(text))
        #expect(ChatPathReference(text)?.path == path)
        #expect(ChatPathReference(text)?.line == line)
    }

    @Test(arguments: ["", "https://example.invalid/a.swift", "two\nlines", "a:1:2:3"])
    func notPaths(text: String) {
        #expect(ChatPathReference(text) == nil)
    }

    @Test func theResolverLinksOnlyExistingFilesInsideTheFolder() {
        let resolver = Self.resolver
        #expect(resolver.link(for: "Sources/A.swift:12")
            == ChatFileLink(url: URL(filePath: "/work/demo/Sources/A.swift"), line: 12))
        #expect(resolver.link(for: "/work/demo/Sources/A.swift")?.line == nil)
        #expect(resolver.link(for: "./Sources/../Sources/A.swift") != nil, "dots resolve")
        #expect(resolver.link(for: "My File.swift") != nil, "spaces")
        #expect(resolver.link(for: "Sources/B.swift") == nil, "missing")
        #expect(resolver.link(for: "../demo/Sources/A.swift") != nil, "back inside after ..")
        #expect(resolver.link(for: "../other/A.swift") == nil, "outside")
        #expect(resolver.link(for: "/work/demo") == nil, "the folder itself")
    }

    @Test func codeSpansBecomeLinksOutsideCodeBlocksOnly() {
        let markdown = "Edit `Sources/A.swift:3` not `x`, see [`Sources/A.swift`](Sources/A.swift).\n```\n`Sources/A.swift`\n```"
        let linked = ChatLinkedMarkdown.make(markdown, resolver: Self.resolver, limit: 10)
        let destination = ChatLinkedMarkdown.url(for: "Sources/A.swift:3")
        #expect(linked.markdown
            .hasPrefix("Edit [`Sources/A.swift:3`](\(destination)) not `x`, see [`Sources/A.swift`]"))
        #expect(linked.markdown.hasSuffix("```\n`Sources/A.swift`\n```"))
        #expect(linked.links.count == 1)
        #expect(ChatLinkedMarkdown.pathText(of: URL(string: destination) ?? Self.folder) == "Sources/A.swift:3")
        #expect(ChatLinkedMarkdown.make(markdown, resolver: Self.resolver, limit: 0).links.isEmpty, "the limit holds")
    }

    @Test func toolRowsShortenPathsAndSayTheirState() {
        let edit = ChatToolCall(
            id: "e", name: "Edit", summary: "/work/demo/Sources/A.swift", status: .ok,
            editPatch: ChatEditPatch(hunks: [ChatEditHunk(
                oldStart: 1, oldLines: 2, newStart: 1, newLines: 3, lines: [" a", "-b", "+c", "+d"]
            )], isTruncated: false)
        )
        let presentation = ChatToolPresentation(edit, workingFolder: Self.folder)
        #expect(presentation.summary == "Sources/A.swift")
        #expect(presentation.symbol == SymbolName.chatToolEdit)
        #expect(presentation.trailing == .patch(added: 2, removed: 1))
        let bash = ChatToolCall(id: "b", name: "Bash", summary: "/usr/bin/true", status: .running)
        #expect(ChatToolPresentation(bash, workingFolder: Self.folder).summary == "/usr/bin/true")
        #expect(ChatToolTrailing(bash) == .running)
        let image = ChatImageRef(
            location: ChatContentRef(lineOffset: 0, lineLength: 1, blockPath: [0]), mediaType: "image/png",
            byteCount: 38000, pixelWidth: nil, pixelHeight: nil
        )
        #expect(ChatToolTrailing(ChatToolCall(id: "r", name: "Read", summary: "", status: .ok, images: [image]))
            == .images(count: 1, bytes: 38000))
        #expect(ChatToolTrailing(ChatToolCall(id: "x", name: "Bash", summary: "", status: .error)) == .error)
        #expect(ChatToolPresentation.symbol(for: "SomethingNew") == SymbolName.chatToolOther)
    }

    @Test func diffLinesKeepHunksAndCut() {
        let patch = ChatEditPatch(hunks: [
            ChatEditHunk(oldStart: 1, oldLines: 1, newStart: 1, newLines: 1, lines: ["-old", "+new"]),
            ChatEditHunk(oldStart: 9, oldLines: 1, newStart: 9, newLines: 2, lines: [" same", "+added"]),
        ], isTruncated: false)
        let all = ChatDiffLines.lines(of: patch, limit: 10)
        #expect(all.lines.map(\.kind) == [.removed, .added, .hunkHeader, .context, .added])
        #expect(all.lines.map(\.text) == ["old", "new", "@@ -9,1 +9,2 @@", "same", "added"])
        #expect(!all.isCut)
        let cut = ChatDiffLines.lines(of: patch, limit: 2)
        #expect(cut.lines.count == 2)
        #expect(cut.isCut)
    }

    @Test func thumbnailsKeepTheirAspectInsideTheirBounds() {
        #expect(ChatThumbnailSize.size(pixelWidth: 2000, pixelHeight: 1000, maxSide: 200, minSide: 20)
            == CGSize(width: 200, height: 100))
        #expect(
            ChatThumbnailSize.size(pixelWidth: 50, pixelHeight: 40, maxSide: 200, minSide: 20)
                == CGSize(width: 50, height: 40),
            "never upscaled"
        )
        #expect(
            ChatThumbnailSize.size(pixelWidth: 4000, pixelHeight: 10, maxSide: 200, minSide: 20)
                == CGSize(width: 200, height: 20),
            "at least the smallest side"
        )
        #expect(ChatThumbnailSize.size(pixelWidth: nil, pixelHeight: 5, maxSide: 200, minSide: 20)
            == CGSize(width: 200, height: 150))
    }

    @Test func theJournalReloadsWhenItNoLongerReachesBack() {
        var journal = ChatListJournal(capacity: 2)
        journal.record(.append(count: 1))
        journal.record(.update("a"))
        #expect(journal.changes(since: 0) == [.append(count: 1), .update("a")])
        journal.record(.update("b"))
        #expect(journal.changes(since: 1) == [.update("a"), .update("b")])
        #expect(journal.changes(since: 0) == [.reload], "the first change was dropped")
        #expect(journal.changes(since: 3).isEmpty)
    }

    @Test func textCapsSayWhenTheyCut() {
        #expect(ChatTextCap.lines("a\nb\nc", max: 2) == ("a\nb", true))
        #expect(ChatTextCap.lines("a\nb", max: 2) == ("a\nb", false))
        #expect(ChatTextCap.characters("abcdef", max: 3) == ("abc", true))
    }

    @Test(arguments: ["en", "vi"])
    func statesSayWhatHappenedInEachLanguage(language: String) {
        let locale = Locale(identifier: language)
        let bundle = LocalizedBundle.bundle(for: locale)
        let home = URL(filePath: "/Users/sample", directoryHint: .isDirectory)
        let notFound = ChatStateText(
            state: .notFound(foldersSearched: [
                URL(filePath: "/Users/sample/Library/Claude Work", directoryHint: .isDirectory),
                home.appending(path: ".claude", directoryHint: .isDirectory),
                URL(filePath: "/Users/samples/.claude", directoryHint: .isDirectory),
                URL(filePath: "/opt/claude/../shared", directoryHint: .isDirectory),
            ]),
            home: home, bundle: bundle, locale: locale
        )
        // Lead note (d): the given home becomes `~`, not the process's home; a sibling folder sharing its prefix
        // does not, and `..` is resolved.
        #expect(notFound.folders == ["~/Library/Claude Work", "~/.claude", "/Users/samples/.claude", "/opt/shared"])
        #expect(notFound.offersChooseFolder)
        let states: [ChatViewState] = [
            .locating, .notAgentTab, .transcriptMissing, .showing, .failed(.notFound(path: "/x/s.jsonl")),
        ]
        let titles = states.map { ChatStateText(state: $0, home: home, bundle: bundle, locale: locale).title }
        #expect(Set(titles).count == titles.count, "each state says something of its own")
        #expect(!titles.contains { $0.hasPrefix("chat.") }, "every key has a \(language) text")
    }

    /// An unreadable transcript names its path with the given home as `~`, not the process's home.
    @Test(arguments: ["en", "vi"])
    func failedStateAbbreviatesTheGivenHome(language: String) throws {
        let locale = Locale(identifier: language)
        let home = URL(filePath: "/Users/sample", directoryHint: .isDirectory)
        let failed = ChatStateText(
            state: .failed(.unreadable(path: "/Users/sample/.claude/projects/demo/s.jsonl")),
            home: home, bundle: LocalizedBundle.bundle(for: locale), locale: locale
        )
        let message = try #require(failed.message)
        #expect(message.contains("~/.claude/projects/demo/s.jsonl"))
        #expect(!message.contains("/Users/sample"))
    }
}
