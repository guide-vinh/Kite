import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// FOLDERLINK (FR-TERM-107): an existing folder is opened, a package is only selected, also behind a symlink or with
/// another name; files, missing names and anything in an automounted folder give nothing.
@MainActor
final class FolderPathResolverTests {
    let root: URL
    let home: URL
    private let manager = FileManager.default

    init() throws {
        root = try TerminalTestSupport.makeTemporaryDirectory().resolvingSymlinksInPath()
        home = root.appending(path: "home", directoryHint: .isDirectory)
        for name in ["home/out", "my dir", "Tools.app/Contents"] {
            try manager.createDirectory(at: root.appending(path: name), withIntermediateDirectories: true)
        }
        try Data("x".utf8).write(to: root.appending(path: "notes"))
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    private func path(_ name: String) -> String {
        root.appending(path: name).path(percentEncoded: false)
    }

    private func link(_ name: String, to target: String) throws -> String {
        try manager.createSymbolicLink(atPath: path(name), withDestinationPath: target)
        return path(name)
    }

    private func action(_ paths: String...) async -> TerminalLinkAction? {
        let folder = TerminalImagePath(candidates: paths.map { .init(path: $0, cellRanges: []) })
        return await TerminalFolderPathResolver.action(for: folder, home: home)
    }

    /// The action's kind and path: folder URLs differ in their trailing slash.
    private func summary(_ action: TerminalLinkAction?) -> String? {
        switch action {
        case let .openFolder(url): "open " + trimmed(url)
        case let .revealInFinder(url): "select " + trimmed(url)
        default: nil
        }
    }

    private func trimmed(_ url: URL) -> String {
        let path = url.path(percentEncoded: false)
        return path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    @Test func anExistingFolderOpens() async {
        #expect(await summary(action(path("my dir"))) == "open " + path("my dir"))
        #expect(await summary(action(path("my dir") + "/")) == "open " + path("my dir"))
        #expect(await summary(action("~/out")) == "open " + path("home/out"))
        #expect(await summary(action(path("my dir is here"), path("my dir"))) == "open " + path("my dir"))
    }

    @Test func aPackageIsOnlySelectedAlsoBehindALink() async throws {
        #expect(await summary(action(path("Tools.app"))) == "select " + path("Tools.app"))
        let alias = try link("plain-name", to: path("Tools.app"))
        #expect(await summary(action(alias)) == "select " + path("Tools.app"))
        let folder = try link("folder-link", to: "my dir")
        #expect(await summary(action(folder)) == "open " + path("my dir"))
    }

    @Test func filesAndMissingNamesGiveNothing() async throws {
        #expect(await action(path("notes")) == nil)
        #expect(await action(path("gone")) == nil)
        #expect(try await action(link("loop", to: "loop")) == nil)
    }

    /// The control: the same folder is found when it is not under an automount root.
    @Test func nothingUnderAnAutomountIsLookedUp() throws {
        let alias = try link("remote", to: path("my dir"))
        for printed in [path("my dir"), alias] {
            let folder = TerminalImagePath(candidates: [.init(path: printed, cellRanges: [])])
            #expect(TerminalFolderPathResolver.resolve(folder, home: home, automountRoots: []) != nil)
            let local = URL(filePath: path("my dir")).resolvingSymlinksInPath().path(percentEncoded: false)
            let roots = [local, "/private" + local]
            #expect(TerminalFolderPathResolver.resolve(folder, home: home, automountRoots: roots) == nil)
        }
    }
}
