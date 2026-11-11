import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// `TerminalPathLocationResolver` (brief 49 P3, FR-TERM-26) over a temp project: relative to the shell's folder,
/// then the project root; absolute inside and outside; a symlink out of the project is revealed; missing files and
/// folders give nothing. Each test makes its own temp folder; nothing is opened.
final class PathLocationResolverTests {
    let root: URL
    let project: URL
    let outside: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "kite-49p3-\(UUID().uuidString)")
        project = root.appending(path: "project")
        outside = root.appending(path: "outside")
        try FileManager.default.createDirectory(at: project.appending(path: "src"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: project.appending(path: "sub"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try Data("a".utf8).write(to: project.appending(path: "src/a.swift"))
        try Data("b".utf8).write(to: project.appending(path: "sub/b.swift"))
        try Data("c".utf8).write(to: outside.appending(path: "notes.txt"))
        try FileManager.default.createSymbolicLink(
            at: project.appending(path: "escape.txt"), withDestinationURL: outside.appending(path: "notes.txt")
        )
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    private var projectRoot: String {
        project.path(percentEncoded: false)
    }

    private func location(_ path: String, line: Int = 3, column: Int? = nil) -> TerminalPathLocation {
        TerminalPathLocation(path: path, line: line, column: column, cellRanges: [])
    }

    private func resolve(_ path: String, column: Int? = nil, shell: URL?, root: String?) -> TerminalLinkAction? {
        TerminalPathLocationResolver.resolve(location(path, column: column), shellFolder: shell, projectRoot: root)
    }

    private func resolved(_ url: URL) -> URL {
        url.resolvingSymlinksInPath()
    }

    @Test func relativePathIsTriedInTheShellFolderFirst() {
        let action = resolve("b.swift", column: 2, shell: project.appending(path: "sub"), root: projectRoot)
        let file = resolved(project.appending(path: "sub/b.swift"))
        #expect(action == .openInEditor(file, TerminalFileLine(line: 3, column: 2)))
    }

    @Test func relativePathFallsBackToTheProjectRoot() {
        let action = resolve("./src/a.swift", shell: project.appending(path: "sub"), root: projectRoot)
        #expect(action == .openInEditor(resolved(project.appending(path: "src/a.swift")), TerminalFileLine(line: 3)))
    }

    @Test func withoutAShellFolderOnlyTheProjectRootIsTried() {
        let action = resolve("src/a.swift", shell: nil, root: projectRoot)
        #expect(action == .openInEditor(resolved(project.appending(path: "src/a.swift")), TerminalFileLine(line: 3)))
        #expect(resolve("b.swift", shell: nil, root: projectRoot) == nil)
    }

    @Test func parentFolderPathsAreStandardized() {
        let action = resolve("../src/a.swift", shell: project.appending(path: "sub"), root: projectRoot)
        #expect(action == .openInEditor(resolved(project.appending(path: "src/a.swift")), TerminalFileLine(line: 3)))
    }

    @Test func absolutePathInsideTheProjectOpensInTheEditor() {
        let file = project.appending(path: "src/a.swift")
        let action = resolve(file.path(percentEncoded: false), column: 7, shell: outside, root: projectRoot)
        #expect(action == .openInEditor(resolved(file), TerminalFileLine(line: 3, column: 7)))
    }

    @Test func absolutePathOutsideTheProjectIsRevealed() {
        let file = outside.appending(path: "notes.txt")
        #expect(resolve(file.path(percentEncoded: false), shell: nil, root: projectRoot) ==
            .revealInFinder(resolved(file)))
    }

    @Test func relativePathInAShellFolderOutsideTheProjectIsRevealed() {
        let action = resolve("notes.txt", shell: outside, root: projectRoot)
        #expect(action == .revealInFinder(resolved(outside.appending(path: "notes.txt"))))
    }

    @Test func symlinkOutOfTheProjectIsRevealed() {
        let action = resolve("escape.txt", shell: nil, root: projectRoot)
        #expect(action == .revealInFinder(resolved(outside.appending(path: "notes.txt"))))
    }

    @Test func withoutAProjectAFileIsRevealed() {
        let file = project.appending(path: "src/a.swift")
        #expect(resolve(file.path(percentEncoded: false), shell: nil, root: nil) == .revealInFinder(resolved(file)))
    }

    @Test func missingFileGivesNothing() {
        #expect(resolve("src/missing.swift", shell: project, root: projectRoot) == nil)
        #expect(resolve("/no/such/kite/file.c", shell: nil, root: projectRoot) == nil)
    }

    @Test func folderGivesNothing() {
        #expect(resolve("./src", shell: nil, root: projectRoot) == nil)
        #expect(resolve(project.appending(path: "sub").path(percentEncoded: false), shell: nil, root: nil) == nil)
    }

    @Test func candidatesAreTriedOnceEach() {
        let candidates = TerminalPathLocationResolver.candidates(
            for: "a/b.c",
            shellFolder: project,
            projectRoot: projectRoot
        )
        #expect(candidates == [project.appending(path: "a/b.c").path(percentEncoded: false)])
    }

    @Test func asyncActionResolvesOffTheCaller() async {
        let action = await TerminalPathLocationResolver.action(
            for: location("src/a.swift"), shellFolder: nil, projectRoot: projectRoot
        )
        #expect(action == .openInEditor(resolved(project.appending(path: "src/a.swift")), TerminalFileLine(line: 3)))
    }
}
