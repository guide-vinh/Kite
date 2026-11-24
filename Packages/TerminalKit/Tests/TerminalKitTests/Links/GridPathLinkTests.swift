import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Kite engine, brief 49 P3 (FR-TERM-26): ⌘-hover over a `path:line[:col]` underlines it (no file system check);
/// ⌘-click resolves it (OSC 7 folder, else the shell folder seam, then the project root) and the spy gets the editor
/// call with line and column. A plain click and a missing file do nothing. Temp project; nothing is opened.
@MainActor
final class GridPathLinkTests {
    let root: URL
    let project: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "kite-49p3-grid-\(UUID().uuidString)")
        project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project.appending(path: "src"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: project.appending(path: "sub"), withIntermediateDirectories: true)
        try Data("a".utf8).write(to: project.appending(path: "src/a.swift"))
        try Data("b".utf8).write(to: project.appending(path: "sub/b.swift"))
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    private func harness(_ text: String) throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.view.projectRoot = project.path(percentEncoded: false)
        harness.feed(text)
        return harness
    }

    private func resolved(_ relative: String) -> URL {
        project.appending(path: relative).resolvingSymlinksInPath()
    }

    @Test func commandClickOpensTheFileAtLineAndColumn() async throws {
        let harness = try harness("error at src/a.swift:3:2: boom\r\n")
        try harness.click(column: 12.5, row: 0.5, modifiers: .command)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls == [.openInEditor(resolved("src/a.swift"), TerminalFileLine(line: 3, column: 2))])
        #expect(!harness.view.hasSelection)
    }

    @Test func relativePathFollowsTheOSC7Folder() async throws {
        let folder = project.appending(path: "sub").absoluteString
        let harness = try harness("\u{1B}]7;\(folder)\u{07}b.swift:4\r\n")
        harness.view.shellFolder = { nil }
        try harness.click(column: 1.5, row: 0.5, modifiers: .command)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls == [.openInEditor(resolved("sub/b.swift"), TerminalFileLine(line: 4))])
    }

    @Test func withoutOSC7TheShellFolderSeamIsUsed() async throws {
        let harness = try harness("b.swift:9\r\n")
        let sub = project.appending(path: "sub")
        harness.view.shellFolder = { sub }
        try harness.click(column: 1.5, row: 0.5, modifiers: .command)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls == [.openInEditor(resolved("sub/b.swift"), TerminalFileLine(line: 9))])
    }

    @Test func missingFileOpensNothing() async throws {
        let harness = try harness("src/missing.swift:3\r\n")
        try harness.click(column: 2.5, row: 0.5, modifiers: .command)
        #expect(harness.view.pathLinkTask != nil)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls.isEmpty)
    }

    @Test func plainClickOpensNothing() throws {
        let harness = try harness("src/a.swift:3\r\n")
        try harness.click(column: 2.5, row: 0.5)
        #expect(harness.view.pathLinkTask == nil)
        #expect(harness.links.calls.isEmpty)
    }

    @Test func urlOnTheSameCellsWins() throws {
        let harness = try harness("http://x.example/src/a.swift:3\r\n")
        try harness.click(column: 20.5, row: 0.5, modifiers: .command)
        #expect(harness.view.pathLinkTask == nil)
        #expect(try harness.links.calls == [.openWeb(#require(URL(string: "http://x.example/src/a.swift:3")))])
    }

    @Test func commandHoverUnderlinesTheCandidateWithoutCheckingTheFile() throws {
        let harness = try harness("see nothere/x.c:7:1 now\r\n")
        try LinkTestContent.move(harness, column: 6.5, row: 0.5, command: true)
        let target = try #require(harness.view.linkHover.target)
        #expect(target.source == .pathLocation)
        #expect(target.cellRanges == [
            TerminalTextPosition(line: 0, column: 4) ..< TerminalTextPosition(line: 0, column: 19),
        ])
        #expect(harness.view.overlayDrawState?.link == target.cellRanges)
        #expect(harness.view.toolTip == "nothere/x.c:7:1")
        try LinkTestContent.move(harness, column: 6.5, row: 0.5, command: false)
        #expect(harness.view.linkHover.target == nil)
    }
}
