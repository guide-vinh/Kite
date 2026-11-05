import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// `file://` links on ⌘-click (brief T12 B test 2, Q5): inside the project → `openInEditor`; outside (or `FILE:` in
/// any case) → `revealInFinder`; a symlink inside the project pointing outside → revealed; no project → revealed.
/// Each test makes its own temp folder with a project and an outside folder; the spy opens nothing.
@MainActor
final class GridFileLinkTests {
    let root: URL
    let project: URL
    let outside: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "kite-t12-\(UUID().uuidString)")
        project = root.appending(path: "project")
        outside = root.appending(path: "outside")
        try FileManager.default.createDirectory(at: project.appending(path: "src"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try Data("a".utf8).write(to: project.appending(path: "src/main file.swift"))
        try Data("b".utf8).write(to: outside.appending(path: "notes.txt"))
        try FileManager.default.createSymbolicLink(
            at: project.appending(path: "escape.txt"), withDestinationURL: outside.appending(path: "notes.txt")
        )
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    /// ⌘-clicks an OSC 8 link to `uri` with the view's project root set to `projectRoot`.
    private func commandClick(_ uri: String, projectRoot: String?) throws -> [SpyLinkHandler.Call] {
        let harness = try GridMouseHarness()
        harness.view.projectRoot = projectRoot
        harness.feed(LinkTestContent.osc8(uri))
        try harness.click(column: 1.5, row: 0.5, modifiers: .command)
        return harness.links.calls
    }

    private func resolved(_ url: URL) -> URL {
        url.resolvingSymlinksInPath()
    }

    @Test func fileInsideTheProjectOpensInTheEditor() throws {
        let file = project.appending(path: "src/main file.swift")
        let calls = try commandClick(file.absoluteString, projectRoot: project.path(percentEncoded: false))
        #expect(calls == [.openInEditor(resolved(file), nil)])
    }

    @Test func fileOutsideTheProjectIsRevealed() throws {
        let file = outside.appending(path: "notes.txt")
        let calls = try commandClick(file.absoluteString, projectRoot: project.path(percentEncoded: false))
        #expect(calls == [.revealInFinder(resolved(file))])
    }

    @Test func upperCaseFileSchemeOutsideTheProjectIsRevealed() throws {
        let file = outside.appending(path: "notes.txt")
        let uri = "FILE://" + file.absoluteString.dropFirst("file://".count)
        let calls = try commandClick(uri, projectRoot: project.path(percentEncoded: false))
        #expect(calls == [.revealInFinder(resolved(file))])
    }

    @Test func symlinkInsideTheProjectPointingOutsideIsRevealed() throws {
        let link = project.appending(path: "escape.txt")
        let calls = try commandClick(link.absoluteString, projectRoot: project.path(percentEncoded: false))
        #expect(calls == [.revealInFinder(resolved(outside.appending(path: "notes.txt")))])
    }

    @Test func withoutAProjectEveryFileIsRevealed() throws {
        let file = project.appending(path: "src/main file.swift")
        let calls = try commandClick(file.absoluteString, projectRoot: nil)
        #expect(calls == [.revealInFinder(resolved(file))])
    }

    @Test func projectReachedThroughASymlinkStillCountsAsInside() throws {
        let alias = root.appending(path: "alias")
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: project)
        let file = alias.appending(path: "src/main file.swift")
        let calls = try commandClick(file.absoluteString, projectRoot: project.path(percentEncoded: false))
        #expect(calls == [.openInEditor(resolved(project.appending(path: "src/main file.swift")), nil)])
    }

    /// T12w B2: the URI fragment's line target travels with the editor decision.
    @Test func fileInsideTheProjectKeepsTheFragmentLine() throws {
        let file = project.appending(path: "src/main file.swift")
        let calls = try commandClick(file.absoluteString + "#L12:3", projectRoot: project.path(percentEncoded: false))
        #expect(calls == [.openInEditor(resolved(file), TerminalFileLine(line: 12, column: 3))])
    }

    /// T12w B2: a fragment that is not a line target still opens the file, at no line.
    @Test func fileWithAnUnknownFragmentOpensAtNoLine() throws {
        let file = project.appending(path: "src/main file.swift")
        let calls = try commandClick(file.absoluteString + "#intro", projectRoot: project.path(percentEncoded: false))
        #expect(calls == [.openInEditor(resolved(file), nil)])
    }

    /// T12w B2: a line fragment on a file outside the project does not change the decision.
    @Test func fileOutsideTheProjectWithALineIsStillRevealed() throws {
        let file = outside.appending(path: "notes.txt")
        let calls = try commandClick(file.absoluteString + "#L5", projectRoot: project.path(percentEncoded: false))
        #expect(calls == [.revealInFinder(resolved(file))])
    }
}
