import Foundation
@testable import Kite
import Testing

/// The real file checks of a single-file open (FR-PRJ-11) in a temporary folder: canonical paths through a symbolic
/// link, missing files, folders, URLs that are not files, and the home-folder guard.
struct FileManagerOpenedFileInspectorTests {
    private let root: URL

    init() throws {
        root = FileManager.default.temporaryDirectory
            .appending(path: "kite-sfo-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: root.appending(path: "real/project", directoryHint: .isDirectory), withIntermediateDirectories: true
        )
        try Data("text".utf8).write(to: root.appending(path: "real/project/notes.md"))
        try FileManager.default.createSymbolicLink(
            at: root.appending(path: "link"), withDestinationURL: root.appending(path: "real")
        )
    }

    private func cleanUp() {
        // Best effort: a leftover temporary folder changes no later test (each run uses a new name).
        try? FileManager.default.removeItem(at: root)
    }

    private var inspector: FileManagerOpenedFileInspector {
        FileManagerOpenedFileInspector(homeDirectory: root.appending(path: "home", directoryHint: .isDirectory))
    }

    @Test func aPathThroughASymbolicLinkLandsInTheValidatedProject() async throws {
        defer { cleanUp() }
        let project = try await FileManagerFolderValidator().validateDirectory(root.appending(path: "real/project"))
        let opened = try await inspector.inspect(root.appending(path: "link/project/notes.md"))
        #expect(opened.folder == project, "the same canonical form as the project folder")
        #expect(ProjectRootMatch.deepest(containing: opened.url, among: [project]) == project)
        #expect(opened.url.lastPathComponent == "notes.md")
        #expect(!opened.isFolderTooBroad)
    }

    @Test func aMissingFileIsNotFound() async {
        defer { cleanUp() }
        let missing = root.appending(path: "real/project/gone.md")
        await #expect(throws: FileOpenError.notFound(path: missing.path(percentEncoded: false))) {
            try await inspector.inspect(missing)
        }
    }

    @Test func aFolderIsNotAFile() async {
        defer { cleanUp() }
        let folder = root.appending(path: "real/project", directoryHint: .isDirectory)
        await #expect(throws: FileOpenError.notAFile(path: folder.path(percentEncoded: false))) {
            try await inspector.inspect(folder)
        }
    }

    @Test func aURLThatIsNoFileIsNotAFile() async throws {
        defer { cleanUp() }
        let url = try #require(URL(string: "https://example.invalid/notes.md"))
        await #expect(throws: FileOpenError.notAFile(path: url.absoluteString)) {
            try await inspector.inspect(url)
        }
    }

    @Test func aFileDirectlyInTheHomeFolderHasATooBroadFolder() async throws {
        defer { cleanUp() }
        let home = root.appending(path: "home", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        try Data("text".utf8).write(to: home.appending(path: "todo.txt"))
        #expect(try await inspector.inspect(home.appending(path: "todo.txt")).isFolderTooBroad)
    }
}
