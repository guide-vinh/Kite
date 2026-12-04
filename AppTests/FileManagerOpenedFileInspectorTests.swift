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

    /// A `.git` folder (a repository) or a `.git` file (a linked worktree or submodule) marks the working tree's root.
    @Test(arguments: [true, false])
    func theEnclosingWorkingTreeIsFound(gitIsFolder: Bool) async throws {
        defer { cleanUp() }
        let project = root.appending(path: "real/project", directoryHint: .isDirectory)
        let git = project.appending(path: ".git")
        if gitIsFolder {
            try FileManager.default.createDirectory(at: git, withIntermediateDirectories: true)
        } else {
            try Data("gitdir: elsewhere".utf8).write(to: git)
        }
        let nested = project.appending(path: "src/app", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: nested.appending(path: "config.json"))
        let opened = try await inspector.inspect(root.appending(path: "link/project/src/app/config.json"))
        let validated = try await FileManagerFolderValidator().validateDirectory(project)
        #expect(opened.repositoryRoot.map(DirectoryKey.init) == DirectoryKey(validated), "canonical, through the link")
        #expect(opened.projectFolder == opened.repositoryRoot)
        #expect(DirectoryKey(opened.folder) != DirectoryKey(validated))
    }

    @Test func outsideARepositoryTheProjectFolderIsTheFilesFolder() async throws {
        defer { cleanUp() }
        let opened = try await inspector.inspect(root.appending(path: "real/project/notes.md"))
        #expect(opened.repositoryRoot == nil)
        #expect(opened.projectFolder == opened.folder)
    }

    /// A dotfiles repository in the home folder is too broad: the file's own folder opens instead.
    @Test func aRepositoryAtTheHomeFolderIsDropped() async throws {
        defer { cleanUp() }
        let home = root.appending(path: "home", directoryHint: .isDirectory)
        let notes = home.appending(path: "notes", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: home.appending(path: ".git"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: notes, withIntermediateDirectories: true)
        try Data("text".utf8).write(to: notes.appending(path: "todo.md"))
        let opened = try await inspector.inspect(notes.appending(path: "todo.md"))
        #expect(opened.repositoryRoot == nil)
        #expect(!opened.isProjectFolderTooBroad)
        #expect(opened.projectFolder.lastPathComponent == "notes")
    }

    @Test func aFileDirectlyInTheHomeFolderHasATooBroadFolder() async throws {
        defer { cleanUp() }
        let home = root.appending(path: "home", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        try Data("text".utf8).write(to: home.appending(path: "todo.txt"))
        #expect(try await inspector.inspect(home.appending(path: "todo.txt")).isFolderTooBroad)
    }
}
