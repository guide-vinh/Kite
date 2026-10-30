import CoreKit
import FileSystemKit
import Foundation
import Testing

/// Which enumerator the index uses, and ranking through `search`.
struct ProjectFileIndexSourceTests {
    private static let root = FileManager.default.temporaryDirectory.appending(path: "IndexSource-does-not-exist")
    private static let loggerFactory = LoggerFactory(subsystem: "FileSystemKitTests")
    private static let gitEntries = [IndexedEntry(relativePath: "from-git.txt", isDirectory: false)]
    private static let walkEntries = [IndexedEntry(relativePath: "from-walk.txt", isDirectory: false)]

    private func makeIndex(git: FakeProjectEnumerator?, walk: FakeProjectEnumerator) -> ProjectFileIndex {
        ProjectFileIndex(gitEnumerator: git, walkEnumerator: walk, loggerFactory: Self.loggerFactory)
    }

    private func paths(_ index: ProjectFileIndex, _ query: String) async -> [String] {
        await index.search(query, limit: 10).map(\.entry.relativePath)
    }

    @Test func gitignoreOnUsesGitEnumerator() async throws {
        let git = FakeProjectEnumerator(.success(Self.gitEntries))
        let walk = FakeProjectEnumerator(.success(Self.walkEntries))
        let index = makeIndex(git: git, walk: walk)

        try await index.rebuild(root: Self.root, options: FileIndexOptions(respectsGitignore: true))

        #expect(await paths(index, "from") == ["from-git.txt"])
        #expect(await walk.calls.isEmpty)
    }

    @Test func gitignoreOffUsesWalk() async throws {
        let git = FakeProjectEnumerator(.success(Self.gitEntries))
        let walk = FakeProjectEnumerator(.success(Self.walkEntries))
        let index = makeIndex(git: git, walk: walk)
        let options = FileIndexOptions(includeHidden: true, respectsGitignore: false)

        try await index.rebuild(root: Self.root, options: options)

        #expect(await paths(index, "from") == ["from-walk.txt"])
        #expect(await git.calls.isEmpty)
        #expect(await walk.calls == [FakeProjectEnumerator.Call(directory: Self.root, options: options)])
    }

    @Test(arguments: [GitError.notARepository, .gitNotFound])
    func noRepositoryFallsBackToWalk(_ error: GitError) async throws {
        let index = makeIndex(
            git: FakeProjectEnumerator(.failure(.git(error))), walk: FakeProjectEnumerator(.success(Self.walkEntries))
        )

        try await index.rebuild(root: Self.root, options: FileIndexOptions())

        #expect(await paths(index, "from") == ["from-walk.txt"])
    }

    @Test func otherGitFailureIsThrownAndKeepsOldContents() async throws {
        let index = makeIndex(
            git: FakeProjectEnumerator(.failure(.git(.commandFailed(exitCode: 2)))),
            walk: FakeProjectEnumerator(.success(Self.walkEntries))
        )
        try await index.rebuild(root: Self.root, options: FileIndexOptions(respectsGitignore: false))

        await #expect(throws: SearchError.git(.commandFailed(exitCode: 2))) {
            try await index.rebuild(root: Self.root, options: FileIndexOptions(respectsGitignore: true))
        }
        #expect(await index.count == 1)
        #expect(await paths(index, "from") == ["from-walk.txt"])
    }

    @Test func shorterPathWinsATieAndLimitApplies() async throws {
        let entries = ["b/c/readme.md", "a/readme.md", "x/readme.md", "zz/readme.md"]
            .map { IndexedEntry(relativePath: $0, isDirectory: false) }
        let index = makeIndex(git: nil, walk: FakeProjectEnumerator(.success(entries)))
        try await index.rebuild(root: Self.root, options: FileIndexOptions())

        let results = await index.search("readme", limit: 3)

        #expect(results.map(\.entry.relativePath) == ["a/readme.md", "x/readme.md", "zz/readme.md"])
        #expect(results.first?.matchedOffsets == [2, 3, 4, 5, 6, 7])
        #expect(await index.search("", limit: 3).isEmpty)
        #expect(await index.search("readme", limit: 0).isEmpty)
    }

    @Test func rankingPrefersBasenameAndWordStarts() async throws {
        let entries = ["foo/other.txt", "src/foo.swift", "src/xfooy.swift"]
            .map { IndexedEntry(relativePath: $0, isDirectory: false) }
        let index = makeIndex(git: nil, walk: FakeProjectEnumerator(.success(entries)))
        try await index.rebuild(root: Self.root, options: FileIndexOptions())

        #expect(await paths(index, "foo") == ["src/foo.swift", "src/xfooy.swift", "foo/other.txt"])
    }
}
