import Foundation
@testable import Kite
import Testing

/// POL1 (ADR 2026-11-24): the editor's "No file open" state makes way under the project switcher, Search Everywhere
/// and Quick Open, as it does under Command History; otherwise a sliver of its hint ("lder", "ywhere") showed beside
/// the card's edge (`switcher-*`, `ts-search-everywhere-*`).
@MainActor
struct EditorEmptyStatePopupCardTests {
    private static let project = URL(filePath: "/projects/maple", directoryHint: .isDirectory)

    @Test func theEmptyStateHidesWhileSearchEverywhereIsOpen() {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: Self.project)
        defer { workspace.close() }
        #expect(!workspace.hidesEditorEmptyState)
        workspace.showSearchEverywhere(.all)
        #expect(workspace.searchEverywhere.isPresented)
        #expect(workspace.hidesEditorEmptyState)
        workspace.searchEverywhere.dismiss()
        #expect(!workspace.hidesEditorEmptyState)
    }

    @Test func theEmptyStateHidesWhileQuickOpenIsOpen() {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: Self.project)
        defer { workspace.close() }
        workspace.quickOpen.present()
        #expect(workspace.quickOpen.isPresented)
        #expect(workspace.hidesEditorEmptyState)
        workspace.quickOpen.dismiss()
        #expect(!workspace.hidesEditorEmptyState)
    }

    /// The switcher is shared by the windows: only its card in this project's window hides this editor's state.
    @Test func theEmptyStateHidesWhileTheProjectSwitcherIsOpenInThisProject() {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: Self.project)
        defer { workspace.close() }
        let switcher = ProjectSwitcherFixture()
        let viewModel = switcher.viewModel
        workspace.isProjectSwitcherPresented = { viewModel.isPresented(in: Self.project) }
        #expect(!workspace.hidesEditorEmptyState)
        viewModel.present(switcher.context(ProjectSwitcherFixture.web))
        #expect(!workspace.hidesEditorEmptyState)
        viewModel.dismiss()
        viewModel.present(switcher.context(Self.project))
        #expect(workspace.hidesEditorEmptyState)
        viewModel.dismiss()
        #expect(!workspace.hidesEditorEmptyState)
    }
}
