import Foundation
@testable import Kite
import Testing

/// A recent project whose folder is gone (project switcher spec §2, §4): shown and marked; nothing opens it; only an
/// explicit user action removes it, and only that entry.
@MainActor
struct ProjectSwitcherMissingFolderTests {
    private typealias Fixture = ProjectSwitcherFixture
    private let fixture = ProjectSwitcherFixture()

    private var viewModel: ProjectSwitcherViewModel {
        fixture.viewModel
    }

    private func selectMissing() throws -> ProjectSwitcherRow {
        viewModel.present(fixture.context())
        viewModel.moveSelection(by: 4)
        return try #require(viewModel.selectedRow)
    }

    @Test func aMissingFolderIsShownAndMarked() throws {
        let row = try selectMissing()
        #expect(row.kind == .missing)
        #expect(row.url == Fixture.gone)
        #expect(row.isRemovable)
    }

    @Test func returnOpensNothingRemovesNothingAndKeepsTheCard() async throws {
        _ = try selectMissing()
        viewModel.confirm()
        await viewModel.openTask?.value
        #expect(viewModel.isPresented)
        #expect(fixture.opener.openedRecents.isEmpty)
        #expect(fixture.presenter.presented.isEmpty)
        #expect(fixture.source.removed.isEmpty)
        #expect(fixture.names.contains("old-api"))
    }

    @Test func aClickOnAMissingRowSelectsItAndOpensNothing() throws {
        viewModel.present(fixture.context())
        try viewModel.confirm(#require(viewModel.rows.last))
        #expect(viewModel.isPresented)
        #expect(viewModel.selectedRow?.url == Fixture.gone)
        #expect(fixture.opener.openedRecents.isEmpty)
    }

    @Test func commandDeleteWithAnEmptyQueryRemovesThatEntryOnly() throws {
        _ = try selectMissing()
        #expect(viewModel.deleteToBeginningOfLine())
        #expect(fixture.source.removed == [Fixture.gone])
        #expect(fixture.names == ["maple-web", "SwiftTerm", "Kite", "kite-site"])
        #expect(viewModel.selectedRow?.url == Fixture.site, "the last row went: the selection clamps")
    }

    @Test func removingMovesTheSelectionToTheNextRowAndHidesAnEmptiedHeader() {
        viewModel.present(fixture.context())
        viewModel.moveSelection(by: 3)
        #expect(viewModel.deleteToBeginningOfLine())
        #expect(viewModel.selectedRow?.url == Fixture.gone, "the next row")
        #expect(viewModel.deleteToBeginningOfLine())
        #expect(viewModel.sections.map(\.kind) == [.open])
        #expect(viewModel.selectedRow?.url == Fixture.kite)
        #expect(fixture.source.removed == [Fixture.site, Fixture.gone])
    }

    @Test func commandDeleteKeepsItsTextMeaningWithAQueryAndOnOpenRows() {
        viewModel.present(fixture.context())
        #expect(!viewModel.deleteToBeginningOfLine(), "an open project is not a recent")
        viewModel.query = "old"
        #expect(viewModel.selectedRow?.url == Fixture.gone)
        #expect(!viewModel.deleteToBeginningOfLine(), "with a query the key deletes text")
        #expect(fixture.source.removed.isEmpty)
    }

    @Test func theContextMenuRemovesThatEntryAndKeepsTheSelection() throws {
        viewModel.present(fixture.context())
        let selected = viewModel.selectedRow?.url
        try viewModel.remove(#require(viewModel.rows.last))
        #expect(fixture.source.removed == [Fixture.gone])
        #expect(viewModel.selectedRow?.url == selected)
    }

    @Test func anOpenRowCannotBeRemoved() throws {
        viewModel.present(fixture.context())
        try viewModel.remove(#require(viewModel.rows.first))
        #expect(fixture.source.removed.isEmpty)
    }

    @Test func removingStartsTheFolderCheckOver() async throws {
        viewModel.present(fixture.context())
        await viewModel.folderCheck?.value
        let checks = fixture.source.checkCount
        try viewModel.remove(#require(viewModel.rows.last))
        await viewModel.folderCheck?.value
        #expect(fixture.source.checkCount == checks + 1)
    }

    /// A folder gone only at open time, through the real picker: the error reaches the window's reporter, the recents
    /// stay, nothing crashes. `validator` does not know the folder, and the row still says it is there.
    @Test func aFolderMissingOnlyAtOpenTimeReportsAndLeavesTheRecentsAlone() async throws {
        let store = FakeSettingsStore()
        store.set([Fixture.site, Fixture.gone], for: AppSettings.recentProjects)
        let picker = ProjectPickerViewModel(
            store: store, picker: FakeFolderPicker(), validator: FakeFolderValidator(directories: []),
            appName: "Kite", logger: WorkspaceFixture.logger, restoresOpenProjects: false
        )
        let railSource = FakeProjectRailSource([Fixture.kite])
        let rail = ProjectRailViewModel(
            source: railSource, switcher: FakeProjectWindowSwitcher(), revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: picker, settings: store,
            announcer: FakeProjectRailAnnouncer(), logger: WorkspaceFixture.logger
        )
        let viewModel = ProjectSwitcherViewModel(
            source: ProjectSwitcherRailSource(rail: rail, opener: picker), rail: rail
        )
        let errors = WorkspaceErrorReporter()
        let presenter = FakeProjectPresenter()
        viewModel.present(ProjectSwitcherContext(projectURL: Fixture.kite, errors: errors, presenter: presenter))
        viewModel.folderCheck?.cancel() // The card opened before the folder went: the row still reads as available.
        await viewModel.folderCheck?.value
        let row = try #require(viewModel.rows.first { $0.url == Fixture.site })
        viewModel.confirm(ProjectSwitcherRow(recent: RecentProjectItem(url: row.url, isAvailable: true)))
        await viewModel.openTask?.value
        #expect(errors.message != nil)
        #expect(presenter.presented.isEmpty)
        #expect(picker.recentURLs == [Fixture.site, Fixture.gone])
        #expect(store.value(for: AppSettings.recentProjects) == [Fixture.site, Fixture.gone])
    }
}
