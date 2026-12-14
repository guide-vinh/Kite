import CoreKit
import Foundation
@testable import Kite
import Testing

/// What opens when files and folders are dropped on a window (FR-PRJ-15).
@MainActor
struct DroppedItemsOpenerTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow
    private let lantern = ProjectWindowsFixture.lantern

    private func file(_ path: String, in folder: URL) -> URL {
        folder.appending(path: path, directoryHint: .notDirectory)
    }

    private final class Folders {
        var opened: [URL] = []
        /// The current window when the folders were opened.
        var current: ProjectWindowID?
    }

    private func opener(_ fixture: FileOpenFixture, folders: Folders = Folders(), directories: Set<URL> = [])
        -> DroppedItemsOpener
    {
        DroppedItemsOpener(
            classifier: FakeOpenedItemClassifier(folders: directories), windows: fixture.projects.windows,
            picker: fixture.projects.picker, files: fixture.files
        ) { urls in
            folders.opened += urls
            folders.current = fixture.projects.windows.currentWindow
        }
    }

    /// `harbor` split: one.txt on the left, two.txt on the right with the keyboard.
    private func splitHarbor(_ fixture: FileOpenFixture) async throws -> EditorTabsViewModel {
        _ = fixture.keyWindow([harbor])
        let tabs = try #require(fixture.workspace(harbor)?.editorTabs)
        for name in ["one.txt", "two.txt"] {
            fixture.setText(file(name, in: harbor))
            await tabs.open(file(name, in: harbor), mode: .permanent)
        }
        let active = try #require(tabs.activeTabID)
        #expect(await tabs.move(active, to: .secondary, atSlot: nil))
        try #require(tabs.isSplit && tabs.panes.focusedPane == .secondary)
        return tabs
    }

    @Test func severalOutsideFilesOpenInPermanentTabsTheLastOneActive() async {
        let fixture = FileOpenFixture()
        _ = fixture.keyWindow([harbor])
        let files = [file("a.txt", in: lantern), file("b.txt", in: lantern)]
        files.forEach(fixture.setText)
        await opener(fixture).open(files, in: harbor, pane: .primary)
        #expect(fixture.tabs(of: harbor).urls == files)
        #expect(fixture.tabs(of: harbor).active == files.last)
        #expect(fixture.workspace(harbor)?.editorTabs.tabs.contains(where: \.isPreview) == false)
        #expect(fixture.projects.windows.window(containing: lantern) == nil, "no project of its own")
        fixture.projects.close()
    }

    @Test func aFileOpensInThePaneItWasDroppedOn() async throws {
        let fixture = FileOpenFixture()
        let tabs = try await splitHarbor(fixture)
        let (left, right) = (file("a.txt", in: lantern), file("b.txt", in: lantern))
        [left, right].forEach(fixture.setText)
        let opener = opener(fixture)
        await opener.open([left], in: harbor, pane: .primary)
        #expect(tabs.tabs(in: .primary).map(\.url) == [file("one.txt", in: harbor), left])
        #expect(tabs.activeTab?.url == left)
        await opener.open([right], in: harbor, pane: .secondary)
        #expect(tabs.tabs(in: .secondary).map(\.url) == [file("two.txt", in: harbor), right])
        #expect(tabs.activeTab?.url == right)
        fixture.projects.close()
    }

    @Test func aFileOpenInTheOtherPaneMovesToThePaneItWasDroppedOn() async throws {
        let fixture = FileOpenFixture()
        let tabs = try await splitHarbor(fixture)
        let file = file("a.txt", in: lantern)
        fixture.setText(file)
        let opener = opener(fixture)
        await opener.open([file], in: harbor, pane: .primary)
        await opener.open([file], in: harbor, pane: .secondary)
        #expect(tabs.tabs(in: .secondary).map(\.url).last == file)
        #expect(tabs.tabs.filter { $0.url == file }.count == 1)
        #expect(tabs.activeTab?.url == file)
        fixture.projects.close()
    }

    /// HANDBACK defect (a): the row selected before stayed selected, and a click on it did not bring its file back.
    @Test func anOutsideFileTakesTheSelectionSoTheRowSelectedBeforeOpensItsFileAgain() async throws {
        let fixture = FileOpenFixture()
        _ = fixture.keyWindow([harbor])
        let workspace = try #require(fixture.workspace(harbor))
        let (row, outside) = (file("one.txt", in: harbor), file("a.txt", in: lantern))
        [row, outside].forEach(fixture.setText)
        await workspace.select(row).value
        await opener(fixture).open([outside], in: harbor, pane: .primary)
        #expect(workspace.editorTabs.activeTab?.url == outside)
        #expect(workspace.selection == outside, "no row of the tree stays selected")
        await workspace.select(row).value
        #expect(workspace.editorTabs.activeTab?.url == row, "a click on the row brings its file back")
        fixture.projects.close()
    }

    @Test func aFileOfAnotherWindowsProjectOpensWhereItWasDropped() async {
        let fixture = FileOpenFixture()
        let target = fixture.projects.window([harbor])
        _ = fixture.keyWindow([meadow])
        let notes = file("notes.md", in: meadow)
        fixture.setText(notes)
        await opener(fixture).open([notes], in: harbor, pane: .primary)
        #expect(fixture.tabs(of: harbor).active == notes)
        #expect(fixture.tabs(of: meadow).urls.isEmpty)
        #expect(fixture.projects.windows.currentWindow == target)
        fixture.projects.close()
    }

    @Test func aFolderOpensAsAProjectFromTheWindowItWasDroppedOnAfterTheFiles() async {
        let fixture = FileOpenFixture()
        let target = fixture.projects.window([harbor])
        _ = fixture.keyWindow([meadow])
        let folders = Folders()
        let file = file("a.txt", in: harbor)
        fixture.setText(file)
        await opener(fixture, folders: folders, directories: [lantern]).open(
            [lantern, file], in: harbor, pane: .primary
        )
        #expect(folders.opened == [lantern])
        #expect(folders.current == target)
        #expect(fixture.tabs(of: harbor).urls == [file])
        fixture.projects.close()
    }

    @Test func welcomeOpensAFileInItsOwnProjectAndAFolderAsAProject() async {
        let fixture = FileOpenFixture()
        _ = fixture.keyWindow([meadow]) // Welcome can be open beside a project window.
        let notes = file("notes.json", in: lantern)
        fixture.setText(notes)
        let opener = opener(fixture, directories: [harbor])
        await opener.openOnWelcome([notes], presenter: fixture.presenter)
        #expect(fixture.presenter.presented == [lantern])
        _ = fixture.projects.workspaces.workspace(for: Project(url: lantern))
        await fixture.files.workspaceCreated(lantern)?.value
        #expect(fixture.tabs(of: lantern).active == notes)
        await opener.openOnWelcome([harbor], presenter: fixture.presenter)
        #expect(fixture.presenter.presented == [lantern, harbor])
        fixture.projects.close()
    }
}
