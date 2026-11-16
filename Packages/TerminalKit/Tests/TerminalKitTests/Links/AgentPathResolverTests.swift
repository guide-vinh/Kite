import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// Step 50 X4b (FR-TERM-55): `TerminalPathLocationResolver` for agent tool paths and bare paths opens only an existing
/// file inside the project, at line 1 when none was printed; outside the project, with no project, or missing, it
/// gives nothing (never Finder). A relative path found outside in the shell folder still opens from the project root.
final class AgentPathResolverTests {
    let root: URL
    let project: URL
    let outside: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "kite-50x4b-\(UUID().uuidString)")
        project = root.appending(path: "project")
        outside = root.appending(path: "outside")
        try FileManager.default.createDirectory(at: project.appending(path: "src"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside.appending(path: "src"), withIntermediateDirectories: true)
        try Data("a".utf8).write(to: project.appending(path: "src/a.swift"))
        try Data("c".utf8).write(to: outside.appending(path: "src/a.swift"))
        try Data("d".utf8).write(to: outside.appending(path: "notes.txt"))
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    private var projectRoot: String {
        project.path(percentEncoded: false)
    }

    private func resolve(
        _ path: String, form: TerminalPathLocationForm, line: Int = 1, printsLine: Bool = false,
        shell: URL? = nil, root: String?
    ) -> TerminalLinkAction? {
        let location = TerminalPathLocation(
            path: path, line: line, column: nil, cellRanges: [], form: form, printsLine: printsLine
        )
        return TerminalPathLocationResolver.resolve(location, shellFolder: shell, projectRoot: root)
    }

    private var projectFile: URL {
        project.appending(path: "src/a.swift").resolvingSymlinksInPath()
    }

    @Test(arguments: [TerminalPathLocationForm.agentTool, .bare])
    func insideTheProjectOpensAtLineOne(form: TerminalPathLocationForm) {
        #expect(resolve("src/a.swift", form: form, root: projectRoot) == .openInEditor(
            projectFile, TerminalFileLine(line: 1)
        ))
    }

    @Test func agentLineIsKept() {
        let action = resolve("src/a.swift", form: .agentTool, line: 12, printsLine: true, root: projectRoot)
        #expect(action == .openInEditor(projectFile, TerminalFileLine(line: 12)))
    }

    @Test(arguments: [TerminalPathLocationForm.agentTool, .bare])
    func outsideTheProjectGivesNothing(form: TerminalPathLocationForm) {
        let absolute = outside.appending(path: "notes.txt").path(percentEncoded: false)
        #expect(resolve(absolute, form: form, root: projectRoot) == nil)
        #expect(resolve(absolute, form: form, root: nil) == nil, "no project: nothing either")
    }

    @Test(arguments: [TerminalPathLocationForm.agentTool, .bare])
    func missingFileGivesNothing(form: TerminalPathLocationForm) {
        #expect(resolve("src/missing.swift", form: form, root: projectRoot) == nil)
        #expect(resolve("src", form: form, root: projectRoot) == nil, "a folder is not a file")
    }

    /// The shell sits outside the project, where a file of that name exists too: the project's copy opens.
    @Test func shellFolderOutsideTheProjectFallsBackToTheRoot() {
        let action = resolve("src/a.swift", form: .bare, shell: outside, root: projectRoot)
        #expect(action == .openInEditor(projectFile, TerminalFileLine(line: 1)))
    }

    /// Step 49's `path:line` keeps revealing a file outside the project.
    @Test func lineSuffixFormStillRevealsOutside() {
        let file = outside.appending(path: "notes.txt")
        let action = resolve(
            file.path(percentEncoded: false), form: .lineSuffix, line: 2, printsLine: true, root: projectRoot
        )
        #expect(action == .revealInFinder(file.resolvingSymlinksInPath()))
    }
}
