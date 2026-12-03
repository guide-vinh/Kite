import Foundation
@testable import Kite
import Testing

/// SECFIX 2 (F4): a chat path is a link only when its real path (symbolic links resolved) is inside the working
/// folder, and a path in or linked into an automounted folder is never looked up. Real temp folders.
final class ChatFileLinkResolverTests {
    let root: URL
    let project: URL
    let outside: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "kite-chatlinks-\(UUID().uuidString)")
        project = root.appending(path: "project", directoryHint: .isDirectory)
        outside = root.appending(path: "outside", directoryHint: .isDirectory)
        for folder in [project.appending(path: "img"), outside] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try Data("png".utf8).write(to: project.appending(path: "img/inside.png"))
        try Data("png".utf8).write(to: outside.appending(path: "secret.png"))
        try link("escape.png", to: outside.appending(path: "secret.png").path(percentEncoded: false))
        try link("img/alias.png", to: "inside.png")
        try link("remote.png", to: "/net/kite-test-host-\(UUID().uuidString)/a.png")
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    private func link(_ name: String, to destination: String) throws {
        try FileManager.default.createSymbolicLink(
            atPath: project.appending(path: name).path(percentEncoded: false), withDestinationPath: destination
        )
    }

    private func resolver(checked: CheckedURLs = CheckedURLs()) -> ChatFileLinkResolver {
        ChatFileLinkResolver(workingFolder: project) { url in
            checked.append(url)
            var isFolder: ObjCBool = false
            return FileManager.default.fileExists(atPath: url.path(percentEncoded: false), isDirectory: &isFolder)
                && !isFolder.boolValue
        }
    }

    @Test func aSymlinkToAFileOutsideTheFolderIsNotALink() {
        #expect(resolver().link(for: "escape.png") == nil)
        let absolute = project.appending(path: "escape.png").path(percentEncoded: false)
        #expect(resolver().link(for: absolute) == nil)
    }

    @Test func aSymlinkToAFileInsideTheFolderIsALink() {
        #expect(resolver().link(for: "img/alias.png")?.url == project.appending(path: "img/alias.png"))
        #expect(resolver().link(for: "img/inside.png") != nil)
    }

    @Test func aPathInOrLinkedIntoAnAutomountIsNeverLookedUp() {
        let checked = CheckedURLs()
        let resolver = resolver(checked: checked)

        #expect(resolver.link(for: "remote.png") == nil)
        #expect(ChatFileLinkResolver(workingFolder: URL(filePath: "/net/kite-test-host")) { _ in true }
            .link(for: "/NET/kite-test-host/a.png") == nil)
        #expect(checked.urls.isEmpty, "isFile looked up \(checked.urls)")
    }

    @Test func theWorkingFolderMayItselfBeASymlink() throws {
        let alias = root.appending(path: "alias", directoryHint: .isDirectory)
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: project)
        let resolver = ChatFileLinkResolver(workingFolder: alias) { url in
            FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
        }

        #expect(resolver.link(for: "img/inside.png") != nil)
        #expect(resolver.link(for: "escape.png") == nil)
    }
}
