import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

/// `ProjectFileIndex` narrowing a typed query to the previous keystroke's survivors: same results as a full scan,
/// and invalidated by every index change.
struct ProjectFileIndexNarrowingTests {
    private static let loggerFactory = LoggerFactory(subsystem: "FileSystemKitTests")
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private static let unlimited = 10000
    private static let smallLimit = 3

    /// Generated paths plus unicode ones (decomposed file-system form and composed form).
    private static let paths: [String] = {
        let words = ["View", "Controller", "Model", "über", "tệp", "Te\u{0323}\u{0302}p", "mới", "readme"]
        var result: [String] = []
        for top in 0 ..< 4 {
            for (offset, word) in words.enumerated() {
                let next = words[(offset + top) % words.count]
                result.append("mod\(top)/feat_\(offset)/\(word)\(next)\(top).swift")
            }
        }
        return result + ["Über/Straße.md", "src/a/b/vc.swift", "a/b", "x"]
    }()

    private func makeIndex(_ paths: [String] = Self.paths) async throws -> ProjectFileIndex {
        let entries = paths.map { IndexedEntry(relativePath: $0, isDirectory: false) }
        let index = ProjectFileIndex(
            gitEnumerator: nil, walkEnumerator: FakeProjectEnumerator(.success(entries)),
            loggerFactory: Self.loggerFactory
        )
        try await index.rebuild(root: Self.root, options: FileIndexOptions())
        return index
    }

    /// The query's result on a new index (no previous query): always a full scan.
    private func fullScan(_ query: String, limit: Int) async throws -> [FuzzyMatch] {
        try await makeIndex().search(query, limit: limit)
    }

    @Test(arguments: ["view", "modelvi", "tệp", "TE\u{0323}\u{0302}P", "über", "ÜberStr", "mới", "a/b", "m0f1", "zz"])
    func typedQueryEqualsFullScanAtEveryKeystroke(_ query: String) async throws {
        let index = try await makeIndex()
        var typed = ""
        for character in query {
            typed.append(character)
            for limit in [Self.smallLimit, Self.unlimited] {
                // The small limit first: narrowing must keep every match, not only the shown ones.
                let narrowed = await index.search(typed, limit: limit)
                #expect(try await narrowed == fullScan(typed, limit: limit), "\(typed) limit \(limit)")
            }
        }
    }

    @Test func survivorsKeepEveryMatchNotOnlyTheTopResults() async throws {
        let index = try await makeIndex()

        let shown = await index.search("mod", limit: Self.smallLimit)
        let survivors = try #require(await index.survivors)

        #expect(shown.count == Self.smallLimit)
        #expect(survivors.indices.count == Self.paths.count(where: { $0.hasPrefix("mod") }))
        #expect(survivors.query == FuzzyMatcher(query: "mod").query)
    }

    @Test func deletingCharactersFallsBackToAFullScan() async throws {
        let index = try await makeIndex()

        _ = await index.search("view", limit: Self.unlimited)
        let afterDeletion = await index.search("vi", limit: Self.unlimited)

        #expect(try await afterDeletion == fullScan("vi", limit: Self.unlimited))
        #expect(try await afterDeletion.count > fullScan("view", limit: Self.unlimited).count)
    }

    @Test func rebuildInvalidatesTheSurvivors() async throws {
        let index = try await makeIndex()
        _ = await index.search("mo", limit: Self.unlimited)
        #expect(await index.survivors != nil)

        try await index.rebuild(root: Self.root, options: FileIndexOptions(includeHidden: true))

        #expect(await index.survivors == nil)
    }

    @Test func applyInvalidatesTheSurvivorsSoNewAndRemovedFilesAreSeen() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        try temp.makeDirectory("src")
        try temp.makeFile("src/zebra.swift")
        try temp.makeFile("src/other.swift")
        let index = ProjectFileIndex(
            gitEnumerator: nil, walkEnumerator: FileManagerProjectEnumerator(loggerFactory: Self.loggerFactory),
            loggerFactory: Self.loggerFactory
        )
        try await index.rebuild(root: temp.url, options: FileIndexOptions())
        #expect(await index.search("zeb", limit: Self.unlimited).map(\.entry.relativePath) == ["src/zebra.swift"])

        try FileManager.default.removeItem(at: temp.url.appending(path: "src/zebra.swift"))
        try temp.makeFile("src/zebu.swift")
        try temp.makeFile("src/zebra2.swift")
        try await index.apply(FileChangeEvent(
            directories: [temp.url.appending(path: "src", directoryHint: .isDirectory)],
            gitMetadataChanged: false, requiresRescan: false
        ))

        #expect(await index.survivors == nil)
        #expect(await index.search("zebr", limit: Self.unlimited).map(\.entry.relativePath) == ["src/zebra2.swift"])
    }
}
