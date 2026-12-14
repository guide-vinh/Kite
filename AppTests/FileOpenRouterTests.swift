import CoreKit
import Foundation
@testable import Kite
import Testing

/// File > Open File…, the Dock and `open -a` for single files (FR-PRJ-11, brief SFO-peer-1): where each file opens.
@MainActor
struct FileOpenRouterTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow
    private let lantern = ProjectWindowsFixture.lantern

    private func file(_ name: String, in folder: URL) -> URL {
        folder.appending(path: name, directoryHint: .notDirectory)
    }

    @Test func aFileInsideTheCurrentWindowsProjectOpensThereAndIsSelected() async {
        let fixture = FileOpenFixture()
        let id = fixture.keyWindow([harbor, meadow])
        let source = file("Sources/App.swift", in: harbor)
        fixture.setText(source)
        await fixture.files.open([source], presenter: fixture.presenter)
        #expect(fixture.projects.windows.activeProject(in: id) == harbor, "its project becomes active")
        #expect(fixture.presenter.presented == [harbor])
        #expect(fixture.projects.fronted.ids == [id], "the window comes forward")
        #expect(fixture.tabs(of: harbor).urls == [source])
        #expect(fixture.tabs(of: harbor).active == source)
        #expect(fixture.workspace(harbor)?.editorTabs.activeTab?.isPreview == false, "a permanent tab")
        #expect(fixture.workspace(harbor)?.selection == source, "the tree selection moves to it")
        #expect(fixture.tabs(of: meadow).urls.isEmpty)
        fixture.projects.close()
    }

    @Test func aFileOfAnotherWindowsProjectActivatesItThereAndBringsThatWindowForward() async {
        let fixture = FileOpenFixture()
        let other = fixture.projects.window([meadow, lantern])
        let current = fixture.keyWindow([harbor])
        let notes = file("notes.md", in: meadow)
        fixture.setText(notes)
        await fixture.files.open([notes], presenter: nil)
        #expect(fixture.projects.windows.activeProject(in: other) == meadow)
        #expect(fixture.projects.windows.activeProject(in: current) == harbor)
        #expect(fixture.projects.fronted.ids == [other])
        #expect(fixture.tabs(of: meadow).urls == [notes])
        #expect(fixture.tabs(of: harbor).urls.isEmpty)
        fixture.projects.close()
    }

    /// Nested roots: the inner project wins, wherever it sits.
    @Test func theDeepestOpenProjectWins() async {
        let fixture = FileOpenFixture()
        let inner = harbor.appending(path: "packages/kit", directoryHint: .isDirectory)
        let outerWindow = fixture.keyWindow([harbor])
        let innerWindow = fixture.projects.window([inner])
        let source = file("Sources/Kit.swift", in: inner)
        fixture.setText(source)
        await fixture.files.open([source], presenter: nil)
        #expect(fixture.tabs(of: inner).urls == [source])
        #expect(fixture.tabs(of: harbor).urls.isEmpty)
        #expect(fixture.projects.fronted.ids == [innerWindow])
        #expect(fixture.projects.windows.activeProject(in: outerWindow) == harbor)
        fixture.projects.close()
    }

    /// Through a symbolic link (and `/var` against `/private/var` in the temporary folder), with the real file checks:
    /// the file lands in the project that holds its real path, in canonical form.
    @Test func aPathThroughASymbolicLinkOpensInItsProject() async throws {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "kite-sfo-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: root.appending(path: "real/project", directoryHint: .isDirectory), withIntermediateDirectories: true
        )
        try Data("text".utf8).write(to: root.appending(path: "real/project/notes.md"))
        try FileManager.default.createSymbolicLink(
            at: root.appending(path: "link"), withDestinationURL: root.appending(path: "real")
        )
        defer {
            // Best effort: a leftover temporary folder changes no later test (each run uses a new name).
            try? FileManager.default.removeItem(at: root)
        }
        let project = try await FileManagerFolderValidator().validateDirectory(root.appending(path: "real/project"))
        let fixture = FileOpenFixture(inspector: FileManagerOpenedFileInspector(homeDirectory: root))
        _ = fixture.keyWindow([harbor])
        let id = fixture.projects.window([project])
        let canonical = project.appending(path: "notes.md", directoryHint: .notDirectory)
        fixture.setText(canonical)
        await fixture.files.open([root.appending(path: "link/project/notes.md")], presenter: nil)
        #expect(fixture.tabs(of: project).urls == [canonical])
        #expect(fixture.projects.fronted.ids == [id])
        #expect(fixture.tabs(of: harbor).urls.isEmpty)
        fixture.projects.close()
    }

    @Test func aFileOutsideEveryProjectOpensInTheCurrentActiveProjectAndTakesTheSelection() async {
        let fixture = FileOpenFixture()
        let id = fixture.keyWindow([harbor, meadow])
        let selected = file("README.md", in: meadow)
        await fixture.workspace(meadow)?.select(selected).value
        let outside = URL(filePath: "/Elsewhere/plan.txt", directoryHint: .notDirectory)
        fixture.setText(outside)
        await fixture.files.open([outside], presenter: fixture.presenter)
        #expect(fixture.presenter.presented == [meadow])
        #expect(fixture.projects.fronted.ids == [id])
        #expect(fixture.tabs(of: meadow).active == outside)
        #expect(fixture.workspace(meadow)?.editorTabs.activeTab?.isPreview == false)
        #expect(
            fixture.workspace(meadow)?.selection == outside,
            "the selection moves to the file, so README.md's row is no longer selected (DROPOPEN4 defect a)"
        )
        #expect(fixture.projects.windows.records.count == 1, "no project and no window is added")
        #expect(fixture.projects.windows.projects(in: id) == [harbor, meadow])
        fixture.projects.close()
    }

    @Test func severalFilesOpenInTurnAndTheLastIsActive() async {
        let fixture = FileOpenFixture()
        _ = fixture.keyWindow([harbor])
        let first = file("a.swift", in: harbor)
        let second = file("b.swift", in: harbor)
        fixture.setText(first)
        fixture.setText(second)
        await fixture.files.open([first, second], presenter: nil)
        #expect(fixture.tabs(of: harbor).urls == [first, second])
        #expect(fixture.tabs(of: harbor).active == second)
        fixture.projects.close()
    }

    @Test func aMaximizedTerminalIsRestoredFirst() async throws {
        let fixture = FileOpenFixture()
        _ = fixture.keyWindow([harbor])
        let workspace = try #require(fixture.workspace(harbor))
        workspace.toolWindows.maximizeTerminal()
        #expect(workspace.toolWindows.isTerminalMaximized)
        let source = file("a.swift", in: harbor)
        fixture.setText(source)
        await fixture.files.open([source], presenter: nil)
        #expect(!workspace.toolWindows.isTerminalMaximized)
        #expect(fixture.tabs(of: harbor).active == source)
        fixture.projects.close()
    }

    @Test func thePickerOpensItsFilesAndCancelOpensNothing() async {
        let fixture = FileOpenFixture()
        _ = fixture.keyWindow([harbor])
        await fixture.files.openFromPicker(presenter: fixture.presenter)
        #expect(fixture.picker.pickCount == 1)
        #expect(fixture.presenter.presented.isEmpty, "cancel changes nothing")
        let source = file("a.swift", in: harbor)
        fixture.setText(source)
        fixture.picker.result = [source]
        await fixture.files.openFromPicker(presenter: fixture.presenter)
        #expect(fixture.tabs(of: harbor).active == source)
        fixture.projects.close()
    }
}
