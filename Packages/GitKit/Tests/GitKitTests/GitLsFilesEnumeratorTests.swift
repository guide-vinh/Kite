import CoreKit
import Foundation
@testable import GitKit
import os
import ProcessKit
import Testing

/// `GitLsFilesEnumerator` against real git in a temp repository.
struct GitLsFilesEnumeratorTests {
    private func file(_ path: String) -> IndexedEntry {
        IndexedEntry(relativePath: path, isDirectory: false)
    }

    private func folder(_ path: String) -> IndexedEntry {
        IndexedEntry(relativePath: path, isDirectory: true)
    }

    private func makeEnumerator(_ sandbox: GitTestSandbox) -> GitLsFilesEnumerator {
        GitLsFilesEnumerator(
            runner: FoundationProcessRunner(logger: Logger(subsystem: GitTestSandbox.subsystem, category: "test")),
            locator: PathExecutableLocator(), environment: sandbox.environment,
            loggerFactory: LoggerFactory(subsystem: GitTestSandbox.subsystem)
        )
    }

    /// Tracked, deleted, untracked (unusual names), ignored and hidden files.
    private func makeRepository(_ sandbox: GitTestSandbox) async throws -> URL {
        let repository = try await sandbox.makeRepository("listing")
        try sandbox.write(".gitignore", "*.log\nbuild/\n", in: repository)
        try sandbox.write("src/a.swift", "a\n", in: repository)
        try sandbox.write("gone.txt", "g\n", in: repository)
        try await sandbox.commitAll("files", in: repository)
        try FileManager.default.removeItem(at: repository.appendingPathComponent("gone.txt"))
        try sandbox.write("new file.txt", "n\n", in: repository)
        try sandbox.write("dir/tệp\nmới.txt", "u\n", in: repository)
        try sandbox.write("x.log", "i\n", in: repository)
        try sandbox.write("build/out.o", "i\n", in: repository)
        try sandbox.write(".env", "h\n", in: repository)
        return repository
    }

    private let visible: Set<IndexedEntry> = [
        IndexedEntry(relativePath: "README.md", isDirectory: false),
        IndexedEntry(relativePath: "src", isDirectory: true),
        IndexedEntry(relativePath: "src/a.swift", isDirectory: false),
        IndexedEntry(relativePath: "new file.txt", isDirectory: false),
        IndexedEntry(relativePath: "dir", isDirectory: true),
        IndexedEntry(relativePath: "dir/tệp\nmới.txt", isDirectory: false),
    ]

    @Test func listsTrackedAndUntrackedWithoutIgnoredDeletedHiddenOrGit() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let entries = try await makeEnumerator(sandbox).entries(
            under: repository, root: repository, options: FileIndexOptions()
        )

        #expect(Set(entries) == visible)
        #expect(entries.count == visible.count)
    }

    @Test func includeHiddenAddsDotFiles() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let entries = try await makeEnumerator(sandbox).entries(
            under: repository, root: repository, options: FileIndexOptions(includeHidden: true)
        )

        #expect(Set(entries) == visible.union([file(".gitignore"), file(".env")]))
    }

    @Test func gitignoreOffAddsIgnoredFiles() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let entries = try await makeEnumerator(sandbox).entries(
            under: repository, root: repository, options: FileIndexOptions(respectsGitignore: false)
        )

        #expect(Set(entries) == visible.union([file("x.log"), folder("build"), file("build/out.o")]))
    }

    @Test func subfolderOnlyListsItsSubtreeRelativeToRoot() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)
        try sandbox.write("src/[x]/*.swift", "glob characters\n", in: repository)
        let folder = repository.appendingPathComponent("src", isDirectory: true)

        let entries = try await makeEnumerator(sandbox).entries(
            under: folder,
            root: repository,
            options: FileIndexOptions()
        )
        let literal = try await makeEnumerator(sandbox).entries(
            under: repository.appendingPathComponent("src/[x]", isDirectory: true), root: repository,
            options: FileIndexOptions()
        )

        #expect(Set(entries) == [file("src/a.swift"), self.folder("src/[x]"), file("src/[x]/*.swift")])
        #expect(literal == [file("src/[x]/*.swift")])
    }

    @Test func rootBelowTheRepositoryTopLevelGivesPathsRelativeToRoot() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)
        let root = repository.appendingPathComponent("src", isDirectory: true)

        let entries = try await makeEnumerator(sandbox).entries(under: root, root: root, options: FileIndexOptions())

        #expect(entries == [file("a.swift")])
    }

    /// An untracked nested repository (not a submodule) is one folder entry, never a file named `nested/`.
    @Test func untrackedNestedRepositoryIsOneFolderEntry() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("outer")
        let nested = try sandbox.makeDirectory("nested", in: repository)
        try await sandbox.git(["init", "-q", "-b", "main"], in: nested)
        try sandbox.write("inner.txt", "i\n", in: nested)

        let entries = try await makeEnumerator(sandbox).entries(
            under: repository, root: repository, options: FileIndexOptions()
        )

        #expect(Set(entries) == [file("README.md"), folder("nested")])
        #expect(entries.count == 2)
    }

    @Test func folderOutsideAnyRepositoryIsNotARepository() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let folder = try sandbox.makeDirectory("plain")

        await #expect(throws: SearchError.git(.notARepository)) {
            try await makeEnumerator(sandbox).entries(under: folder, root: folder, options: FileIndexOptions())
        }
    }
}
