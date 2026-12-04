import CoreKit
import Foundation
@testable import Kite
import Testing

/// Files from Finder's "Open With", the Dock or `open -a` (ADR 2026-12-04-document-types,
/// `OutsideFilePlacement.ownProject`): a file inside an open project opens there; any other file opens its own project,
/// its git working tree's root, else its folder, even with another project window on screen; several files of one
/// project open that project once.
@MainActor
struct FileOpenRouterSystemTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow
    private let lantern = ProjectWindowsFixture.lantern

    private func file(_ path: String, in folder: URL) -> URL {
        folder.appending(path: path, directoryHint: .notDirectory)
    }

    /// The window's view claims the workspace of `project` (when it was still opening) and its waiting files land.
    private func settle(_ project: URL, in fixture: FileOpenFixture) async {
        _ = fixture.projects.workspaces.workspace(for: Project(url: project))
        await fixture.files.workspaceCreated(project)?.value
    }

    @Test func aFileInsideAnOpenProjectOpensThereAndBringsItsWindowForward() async {
        let fixture = FileOpenFixture()
        let other = fixture.projects.window([meadow])
        _ = fixture.keyWindow([harbor])
        let notes = file("docs/notes.md", in: meadow)
        fixture.setText(notes)
        await fixture.files.open([notes], presenter: nil, outside: .ownProject)
        #expect(fixture.projects.fronted.ids == [other])
        #expect(fixture.tabs(of: meadow).active == notes)
        let docs = meadow.appending(path: "docs", directoryHint: .isDirectory)
        #expect(fixture.workspace(meadow)?.tree.isExpanded(docs) == true, "the warm open reveals it too")
        #expect(fixture.workspace(meadow)?.tree.revealRequest?.url == notes)
        #expect(fixture.tabs(of: harbor).urls.isEmpty)
        fixture.projects.close()
    }

    @Test func anOutsideFileOpensItsRepositoryRootNotTheCurrentProject() async {
        let fixture = FileOpenFixture(inspector: FakeOpenedFileInspector(repositories: [meadow]))
        _ = fixture.keyWindow([harbor])
        let source = file("Sources/App/main.swift", in: meadow)
        fixture.setText(source)
        await fixture.files.open([source], presenter: nil, outside: .ownProject)
        #expect(fixture.projects.windows.window(containing: meadow) != nil, "its repository opened as a project")
        await settle(meadow, in: fixture)
        #expect(fixture.tabs(of: meadow).active == source)
        #expect(fixture.workspace(meadow)?.selection == source, "selected in its project's tree")
        let sources = meadow.appending(path: "Sources/App", directoryHint: .isDirectory)
        #expect(fixture.workspace(meadow)?.tree.isExpanded(sources) == true, "its folders are expanded")
        #expect(fixture.workspace(meadow)?.tree.revealRequest?.url == source, "its row is scrolled into view")
        #expect(fixture.workspace(meadow)?.sidebarTab == .files)
        #expect(fixture.tabs(of: harbor).urls.isEmpty, "the current project is left alone")
        fixture.projects.close()
    }

    @Test func anOutsideFileWithoutARepositoryOpensItsFolder() async {
        let fixture = FileOpenFixture()
        _ = fixture.keyWindow([harbor])
        let notes = file("notes.json", in: lantern)
        fixture.setText(notes)
        await fixture.files.open([notes], presenter: nil, outside: .ownProject)
        #expect(fixture.projects.windows.window(containing: lantern) != nil)
        await settle(lantern, in: fixture)
        #expect(fixture.tabs(of: lantern).active == notes)
        #expect(fixture.tabs(of: harbor).urls.isEmpty)
        fixture.projects.close()
    }

    /// Two files of one repository and one of a plain folder: each project opens once, the files land in order.
    @Test func severalFilesAreGroupedByProject() async {
        let fixture = FileOpenFixture(inspector: FakeOpenedFileInspector(repositories: [meadow]))
        let first = file("a/one.js", in: meadow)
        let other = file("plan.md", in: lantern)
        let second = file("b/two.xml", in: meadow)
        [first, other, second].forEach(fixture.setText)
        await fixture.files.open([first, other, second], presenter: nil, outside: .ownProject)
        let projects = fixture.projects.windows.records.flatMap(\.projects)
        #expect(projects.filter { $0 == meadow }.count == 1, "the repository opens once")
        #expect(Set(projects) == [meadow, lantern])
        await settle(meadow, in: fixture)
        await settle(lantern, in: fixture)
        #expect(fixture.tabs(of: meadow).urls == [first, second])
        #expect(fixture.tabs(of: lantern).urls == [other])
        fixture.projects.close()
    }

    /// File > Open File… keeps FR-PRJ-11 case 2: an outside file joins the current active project.
    @Test func thePickerStillOpensAnOutsideFileInTheCurrentProject() async {
        let fixture = FileOpenFixture(inspector: FakeOpenedFileInspector(repositories: [meadow]))
        _ = fixture.keyWindow([harbor])
        let source = file("main.swift", in: meadow)
        fixture.setText(source)
        fixture.picker.result = [source]
        await fixture.files.openFromPicker(presenter: fixture.presenter)
        #expect(fixture.tabs(of: harbor).active == source)
        #expect(fixture.projects.windows.window(containing: meadow) == nil)
        fixture.projects.close()
    }
}
