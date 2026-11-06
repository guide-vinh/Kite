import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The project switcher and the window's other cards close each other (ADR 0034), in both directions, for all four
/// cards, in the real project window, and the keyboard ends up in the card that is shown.
@MainActor
struct ProjectSwitcherCardsTests {
    enum Card: CaseIterable {
        case searchEverywhere, recentFiles, goToLine, findInFiles
    }

    private func show(_ card: Card, in workspace: WorkspaceViewModel) {
        switch card {
        case .searchEverywhere: workspace.showSearchEverywhere(.all)
        case .recentFiles: workspace.showRecentFiles()
        case .goToLine: workspace.showGoToLine()
        case .findInFiles: workspace.showFindInFiles()
        }
    }

    private func isShown(_ card: Card, in workspace: WorkspaceViewModel) -> Bool {
        switch card {
        case .searchEverywhere: workspace.searchEverywhere.isPresented
        case .recentFiles: workspace.quickOpen.isPresented
        case .goToLine: workspace.goToLine.isPresented
        case .findInFiles: workspace.findPopup.isPresented
        }
    }

    /// An editor document is needed for Go to Line.
    private func hosted() async throws -> ProjectSwitcherWindow {
        let hosted = try await ProjectSwitcherWindow.make()
        #expect(await Poll.until { hosted.workspace.editorTabs.activeEditor?.document != nil })
        return hosted
    }

    @Test(arguments: Card.allCases)
    func theSwitcherClosesTheCard(card: Card) async throws {
        let hosted = try await hosted()
        show(card, in: hosted.workspace)
        #expect(isShown(card, in: hosted.workspace))
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        hosted.open()
        #expect(!isShown(card, in: hosted.workspace))
        #expect(!hosted.workspace.quickOpen.isPresented)
        #expect(hosted.viewModel.isPresented(in: SnapshotProject.root))
        #expect(await Poll.until { hosted.fieldEditor() != nil }, "the switcher's field has the keyboard")
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(hosted.fieldEditor() != nil, "\(card): nothing took the keyboard back from the field")
        await hosted.close()
    }

    @Test(arguments: Card.allCases)
    func theCardClosesTheSwitcher(card: Card) async throws {
        let hosted = try await hosted()
        hosted.open()
        #expect(await Poll.until { hosted.fieldEditor() != nil })
        show(card, in: hosted.workspace)
        #expect(!hosted.viewModel.isPresented)
        #expect(isShown(card, in: hosted.workspace))
        await hosted.close()
    }

    @Test func aCardInAnotherWindowLeavesTheSwitcherAlone() async throws {
        let hosted = try await hosted()
        hosted.viewModel.present(hosted.fixture.context(ProjectSwitcherFixture.web))
        hosted.workspace.showRecentFiles()
        #expect(hosted.viewModel.isPresented(in: ProjectSwitcherFixture.web))
        await hosted.close()
    }

    @Test func goToLineWithoutADocumentLeavesTheSwitcherOpen() async throws {
        let hosted = try await ProjectSwitcherWindow.make(files: [])
        hosted.open()
        hosted.workspace.showGoToLine()
        #expect(hosted.viewModel.isPresented, "nothing opened, so nothing closed")
        await hosted.close()
    }
}
