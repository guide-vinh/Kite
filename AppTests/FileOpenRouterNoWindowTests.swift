import CoreKit
import Foundation
@testable import Kite
import Testing

/// Single files with no project window on screen, at a cold launch, and failures (FR-PRJ-11, brief SFO-peer-1 items
/// 3 and 7): the file's folder opens as a project (its remembered tabs kept) unless it is too broad; errors go to the
/// current window's banner, else the Welcome banner.
@MainActor
struct FileOpenRouterNoWindowTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow

    private func file(_ name: String, in folder: URL) -> URL {
        folder.appending(path: name, directoryHint: .notDirectory)
    }

    /// The remembered tabs of `project`: `urls` in order (existing on disk), the first one active.
    private func remember(_ urls: [URL], of project: URL, in fixture: FileOpenFixture) {
        let record = EditorTabsRecord(
            project: project, tabs: urls.map { EditorTabRecord(url: $0, isPreview: false) }, activeIndex: 0
        )
        fixture.projects.store.set([record], for: AppSettings.editorOpenTabs)
        urls.forEach(fixture.setText)
    }

    @Test func withNoProjectWindowTheFolderOpensAsAProjectWithItsRememberedTabs() async throws {
        let fixture = FileOpenFixture()
        let remembered = file("README.md", in: harbor)
        remember([remembered], of: harbor, in: fixture)
        let notes = file("notes.md", in: harbor)
        fixture.setText(notes)
        await fixture.files.open([notes], presenter: fixture.presenter)

        let id = try #require(fixture.projects.windows.window(containing: harbor), "a window holds the folder")
        #expect(fixture.presenter.openedWindows == [id])
        #expect(fixture.projects.picker.recentURLs.first == harbor, "opened the normal way: in the recents")
        #expect(fixture.files.pending[harbor] == [FileOpenDelivery(file: notes, selects: true)], "waits for the view")

        _ = fixture.projects.workspaces.workspace(for: Project(url: harbor)) // The window's view claims it.
        await fixture.files.workspaceCreated(harbor)?.value
        #expect(fixture.tabs(of: harbor).urls == [remembered, notes], "the remembered tab is kept")
        #expect(fixture.tabs(of: harbor).active == notes)
        #expect(fixture.workspace(harbor)?.selection == notes)
        #expect(fixture.files.pending.isEmpty)
        fixture.projects.close()
    }

    /// The window's own start restores the tabs too (`startForLifetime`); a file waiting for it lands after them.
    @Test func theWindowsOwnRestoreRunningFirstStillKeepsTheRememberedTabs() async {
        let fixture = FileOpenFixture()
        let remembered = file("README.md", in: harbor)
        remember([remembered], of: harbor, in: fixture)
        let notes = file("notes.md", in: harbor)
        fixture.setText(notes)
        fixture.projects.workspace.textFiles.hold(remembered)
        await fixture.files.open([notes], presenter: nil)
        let workspace = fixture.projects.workspaces.workspace(for: Project(url: harbor))
        let windowRestore = Task { await workspace.editorTabs.restore() }
        let delivery = fixture.files.workspaceCreated(harbor)
        #expect(await Poll.until { fixture.projects.workspace.textFiles.loads.contains(remembered) })
        fixture.projects.workspace.textFiles.releaseLoads()
        await windowRestore.value
        await delivery?.value
        #expect(fixture.tabs(of: harbor).urls == [remembered, notes])
        #expect(fixture.tabs(of: harbor).active == notes)
        fixture.projects.close()
    }

    @Test(arguments: ["home", "volume", "root"])
    func aTooBroadFolderIsRefusedWithAWelcomeBanner(kind: String) async {
        let folder = URL(filePath: kind == "root" ? "/" : "/Broad/\(kind)", directoryHint: .isDirectory)
        let notes = file("notes.md", in: folder)
        let inspector = FakeOpenedFileInspector(broadFolders: [notes.deletingLastPathComponent()])
        let fixture = FileOpenFixture(inspector: inspector)
        await fixture.files.open([notes], presenter: fixture.presenter)
        let expected = FileOpenError.needsProject(path: notes.path(percentEncoded: false)).errorDescription
        #expect(fixture.projects.picker.errorMessage == expected)
        #expect(fixture.projects.windows.records.isEmpty, "no project is opened")
        #expect(fixture.presenter.presented.isEmpty)
        #expect(fixture.files.pending.isEmpty)
    }

    /// At a cold launch the file waits for the restore and joins the restored window's active project.
    @Test func atAColdLaunchAnOutsideFileJoinsTheRestoredWindow() async {
        let restoredID = ProjectWindowID()
        let (harbor, meadow) = (harbor, meadow)
        let projects = ProjectWindowsFixture(target: .currentWindow) {
            [ProjectWindowRecord(id: restoredID, projects: [harbor, meadow], active: meadow)]
        }
        let fixture = FileOpenFixture(projects: projects)
        let opened = ProjectWindowsFixture.Fronted()
        projects.router.windowOpener = { opened.record($0) }
        let outside = URL(filePath: "/Elsewhere/plan.txt", directoryHint: .notDirectory)
        fixture.setText(outside)
        await fixture.files.open([outside], presenter: nil)
        #expect(projects.windows.records.map(\.id) == [restoredID], "no window of its own")
        #expect(opened.ids == [restoredID])
        #expect(fixture.files.pending[meadow] == [FileOpenDelivery(file: outside, selects: false)])
        _ = projects.workspaces.workspace(for: Project(url: meadow))
        await fixture.files.workspaceCreated(meadow)?.value
        #expect(fixture.tabs(of: meadow).active == outside)
        projects.close()
    }

    @Test func aMissingFileIsReportedInTheCurrentWindowsBanner() async throws {
        let missing = file("gone.md", in: harbor)
        let error = FileOpenError.notFound(path: missing.path(percentEncoded: false))
        let fixture = FileOpenFixture(inspector: FakeOpenedFileInspector(failures: [missing: error]))
        _ = fixture.keyWindow([harbor])
        await fixture.files.open([missing], presenter: nil)
        let workspace = try #require(fixture.workspace(harbor))
        #expect(workspace.errors.message == error.errorDescription)
        #expect(fixture.projects.picker.errorMessage == nil)
        #expect(fixture.tabs(of: harbor).urls.isEmpty)
        fixture.projects.close()
    }

    /// The next file still opens; its successful folder open clears the Welcome banner (FR-PRJ-09 acceptance 3).
    @Test func withoutAProjectWindowAFailureGoesToTheWelcomeBannerAndTheNextFileStillOpens() async {
        let missing = URL(filePath: "/Elsewhere/gone.md", directoryHint: .notDirectory)
        let error = FileOpenError.notFound(path: missing.path(percentEncoded: false))
        let fixture = FileOpenFixture(inspector: FakeOpenedFileInspector(failures: [missing: error]))
        let notes = file("notes.md", in: harbor)
        await fixture.files.open([missing], presenter: fixture.presenter)
        #expect(fixture.projects.picker.errorMessage == ProjectOpenError.file(error).errorDescription)
        await fixture.files.open([missing, notes], presenter: fixture.presenter)
        #expect(fixture.projects.windows.window(containing: harbor) != nil, "the next file still opened")
        #expect(fixture.projects.picker.errorMessage == nil, "the later successful open cleared the banner")
        fixture.projects.close()
    }

    /// A folder that fails validation reports the folder's own error (the Welcome banner) and opens nothing.
    @Test func aFolderThatCannotOpenReportsItsError() async {
        let fixture = FileOpenFixture()
        let unknown = URL(filePath: "/Elsewhere/plan.txt", directoryHint: .notDirectory)
        await fixture.files.open([unknown], presenter: fixture.presenter)
        let folder = unknown.deletingLastPathComponent().path(percentEncoded: false)
        #expect(fixture.projects.picker.errorMessage == ProjectOpenError.notFound(path: folder).errorDescription)
        #expect(fixture.projects.windows.records.isEmpty)
    }
}
