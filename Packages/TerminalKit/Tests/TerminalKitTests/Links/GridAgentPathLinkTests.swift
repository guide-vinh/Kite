import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Kite engine, step 50 X4b (FR-TERM-55): an agent tool path (`Update(src/a.swift)`) or a bare path is underlined on
/// ⌘-hover only once it is known to open (an existing file inside the project), and a ⌘-click opens it in the editor
/// at line 1 (or its printed line); outside the project or missing, the hover shows nothing and the click does
/// nothing (no Finder). An OSC 8 `file://` link with a `:line` suffix opens at that line. Temp project; spies only.
@MainActor
final class GridAgentPathLinkTests {
    let root: URL
    let project: URL
    let outside: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "kite-50x4b-grid-\(UUID().uuidString)")
        project = root.appending(path: "project")
        outside = root.appending(path: "outside")
        try FileManager.default.createDirectory(at: project.appending(path: "src"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try Data("a".utf8).write(to: project.appending(path: "src/a.swift"))
        try Data("b".utf8).write(to: outside.appending(path: "notes.txt"))
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    private func harness(_ text: String) throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.view.projectRoot = project.path(percentEncoded: false)
        harness.view.shellFolder = { nil }
        harness.feed(text)
        return harness
    }

    private var projectFile: URL {
        project.appending(path: "src/a.swift").resolvingSymlinksInPath()
    }

    private var outsidePath: String {
        outside.appending(path: "notes.txt").path(percentEncoded: false)
    }

    @Test func commandClickOnAnAgentToolPathOpensItAtLineOne() async throws {
        let harness = try harness("> Update(src/a.swift)\r\n")
        try harness.click(column: 12.5, row: 0.5, modifiers: .command)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls == [.openInEditor(projectFile, TerminalFileLine(line: 1))])
        #expect(!harness.view.hasSelection)
    }

    @Test func commandClickOnAnAgentToolPathWithALineOpensThere() async throws {
        let harness = try harness("Read(src/a.swift:7)\r\n")
        try harness.click(column: 8.5, row: 0.5, modifiers: .command)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls == [.openInEditor(projectFile, TerminalFileLine(line: 7))])
    }

    @Test func commandClickOnABarePathOpensIt() async throws {
        let harness = try harness("  -  Updated src/a.swift with 2 additions\r\n")
        try harness.click(column: 16.5, row: 0.5, modifiers: .command)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls == [.openInEditor(projectFile, TerminalFileLine(line: 1))])
    }

    @Test func outsideTheProjectNothingHappens() async throws {
        let harness = try harness("Read(\(outsidePath))\r\n")
        try harness.click(column: 8.5, row: 0.5, modifiers: .command)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls.isEmpty, "never revealed in Finder")
    }

    @Test func missingFileNothingHappens() async throws {
        let harness = try harness("Update(src/missing.swift) and src/gone.swift\r\n")
        try harness.click(column: 10.5, row: 0.5, modifiers: .command)
        await harness.view.pathLinkTask?.value
        try harness.click(column: 32.5, row: 0.5, modifiers: .command)
        await harness.view.pathLinkTask?.value
        #expect(harness.links.calls.isEmpty)
    }

    /// The underline waits for the check, then covers the path inside the parentheses only; ⌘ up removes it.
    @Test func hoverUnderlinesAnExistingProjectFileAfterTheCheck() async throws {
        let harness = try harness("> Update(src/a.swift)\r\n")
        try LinkTestContent.move(harness, column: 12.5, row: 0.5, command: true)
        #expect(harness.view.linkHover.target == nil, "not before the file is known to open")
        await harness.view.pathLinkVerifier.checkTask?.value
        let target = try #require(harness.view.linkHover.target)
        #expect(target.cellRanges == [
            TerminalTextPosition(line: 0, column: 9) ..< TerminalTextPosition(line: 0, column: 20),
        ])
        #expect(harness.view.overlayDrawState?.link == target.cellRanges)
        #expect(harness.view.toolTip == "src/a.swift")
        try LinkTestContent.flags(harness, command: false)
        #expect(harness.view.linkHover.target == nil)
    }

    @Test(arguments: ["Update(src/missing.swift)", "Read(OUTSIDE)", "see src/gone.swift"])
    func hoverShowsNothingWhenItWouldNotOpen(line: String) async throws {
        let harness = try harness(line.replacingOccurrences(of: "OUTSIDE", with: outsidePath) + "\r\n")
        try LinkTestContent.move(harness, column: 8.5, row: 0.5, command: true)
        await harness.view.pathLinkVerifier.checkTask?.value
        #expect(harness.view.linkHover.target == nil)
        #expect(harness.view.overlayDrawState?.link.isEmpty != false)
    }

    /// The pointer leaves and comes back: the location is checked again, so a file written meanwhile is found.
    @Test func hoverChecksAgainAfterLeaving() async throws {
        let harness = try harness("Write(src/new.swift)\r\n")
        try LinkTestContent.move(harness, column: 8.5, row: 0.5, command: true)
        await harness.view.pathLinkVerifier.checkTask?.value
        #expect(harness.view.linkHover.target == nil)
        try LinkTestContent.move(harness, column: 30.5, row: 0.5, command: true)
        try Data("n".utf8).write(to: project.appending(path: "src/new.swift"))
        try LinkTestContent.move(harness, column: 8.5, row: 0.5, command: true)
        await harness.view.pathLinkVerifier.checkTask?.value
        #expect(harness.view.linkHover.target?.uri == "src/new.swift")
    }

    @Test(arguments: [(":12", TerminalFileLine(line: 12)), (":12:4", TerminalFileLine(line: 12, column: 4))])
    func osc8FileLinkWithALineSuffixOpensAtThatLine(suffix: String, line: TerminalFileLine) throws {
        let harness = try harness(LinkTestContent.osc8(project.appending(path: "src/a.swift").absoluteString + suffix))
        try harness.click(column: 1.5, row: 0.5, modifiers: .command)
        #expect(harness.links.calls == [.openInEditor(projectFile, line)])
    }

    @Test func osc8FileLinkFragmentStillWins() throws {
        let harness = try harness(LinkTestContent.osc8(project.appending(path: "src/a.swift").absoluteString + "#L5"))
        try harness.click(column: 1.5, row: 0.5, modifiers: .command)
        #expect(harness.links.calls == [.openInEditor(projectFile, TerminalFileLine(line: 5))])
    }
}
