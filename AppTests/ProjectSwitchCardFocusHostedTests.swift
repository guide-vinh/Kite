import AppKit
import CoreKit
import Foundation
@testable import Kite
import Testing

/// Review C, M1: every card that `WorkspaceViewModel.hasOpenCard` counts, left open in harbor while meadow is shown,
/// gets the keyboard back for its field when harbor is shown again (`projectDidShow` leaves the keyboard to the card).
/// Before, Find in Files' query field (`FindPopupNativeField`) did not take it back: no view had the keyboard, so
/// typing, Esc and ↑/↓ did nothing until a click.
@MainActor
@Suite(.serialized)
struct ProjectSwitchCardFocusHostedTests {
    /// The cards `hasOpenCard` counts.
    enum Card: CaseIterable, Sendable {
        case quickOpen, searchEverywhere, goToLine, findInFiles, commandHistory, branchPopup, discard, amend
        case projectSwitcher
    }

    /// Harbor with one changed file (the discard card's row) on a branch, so every git card can open.
    private static let status = GitStatusFactory.status(
        changes: [GitStatusFactory.change("notes.md", worktree: .modified)], root: TwoProjectWindow.harbor
    )

    @Test(arguments: Card.allCases)
    func aCardOpenWhenItsProjectHidGetsTheKeyboardBack(card: Card) async throws {
        let switcher = ProjectSwitcherFixture(open: [TwoProjectWindow.harbor, TwoProjectWindow.meadow], recents: [])
        let hosted = try await TwoProjectWindow.make(gitResult: .success(Self.status), switcher: switcher.viewModel)
        await open(card, in: hosted, switcher: switcher)
        #expect(isOpen(card, in: hosted, switcher: switcher), "the card opened")
        #expect(await Poll.until { hosted.focusedTextField != nil }, "the card's field has the keyboard")
        let field = try #require(hosted.focusedTextField)

        await hosted.showMeadow()
        #expect(await Poll.until { hosted.window.firstResponder === hosted.meadowTerminal }, "meadow's terminal")
        let log = ProjectSwitchFocusHostedTests.ResponderLog(hosted.window)

        await hosted.showHarbor()
        #expect(isOpen(card, in: hosted, switcher: switcher), "the card stayed open")
        #expect(await Poll.until { hosted.focusedTextField === field }, "the card's field has the keyboard back")
        #expect(!((hosted.window.firstResponder as? NSView)?.isHiddenOrHasHiddenAncestor ?? false))
        #expect(!log.responders.contains { isBehindTheCard($0, in: hosted) }, "not the editor or the terminal")
        await hosted.close()
    }

    /// Whether `responder` is harbor's editor text view (not a field editor) or harbor's terminal.
    private func isBehindTheCard(_ responder: NSResponder, in hosted: TwoProjectWindow) -> Bool {
        let isEditorText = (responder as? NSTextView).map { !$0.isFieldEditor } ?? false
        return isEditorText || responder === hosted.harborTerminal
    }

    private func open(_ card: Card, in hosted: TwoProjectWindow, switcher: ProjectSwitcherFixture) async {
        let workspace = hosted.harbor
        switch card {
        case .quickOpen: workspace.showRecentFiles()
        case .searchEverywhere: workspace.showSearchEverywhere(.all)
        case .goToLine: workspace.showGoToLine()
        case .findInFiles: workspace.showFindInFiles()
        case .commandHistory: workspace.showCommandHistory()
        case .branchPopup:
            hosted.fixture.workspace.branches.setBranches(.success(BranchSnapshotWindow.branches))
            #expect(await Poll.until { workspace.branchPopup.isAvailable }, "harbor is a repository")
            workspace.branchPopup.present()
            await workspace.branchPopup.loadTask?.value
        case .discard:
            #expect(await Poll.until { workspace.changes.presentation != nil }, "harbor's changes are listed")
            workspace.changes.requestDiscard(workspace.changes.presentation?.rows(in: .unstaged) ?? [])
            await workspace.changes.waitUntilCountsLoad()
        case .amend:
            #expect(await Poll.until { workspace.changes.presentation != nil }, "harbor's status is read")
            workspace.commit.draft = "Mine"
            workspace.commit.toggleAmend()
            await workspace.commit.waitUntilIdle()
        case .projectSwitcher:
            switcher.viewModel.present(workspace.projectSwitcherContext(presenter: switcher.presenter))
        }
    }

    private func isOpen(_ card: Card, in hosted: TwoProjectWindow, switcher: ProjectSwitcherFixture) -> Bool {
        let workspace = hosted.harbor
        return switch card {
        case .quickOpen: workspace.quickOpen.isPresented
        case .searchEverywhere: workspace.searchEverywhere.isPresented
        case .goToLine: workspace.goToLine.isPresented
        case .findInFiles: workspace.findPopup.isPresented
        case .commandHistory: workspace.commandHistory.isPresented
        case .branchPopup: workspace.branchPopup.isPresented
        case .discard: workspace.changes.discardRequest != nil
        case .amend: workspace.commit.amendCard != nil
        case .projectSwitcher: switcher.viewModel.isPresented(in: TwoProjectWindow.harbor)
        }
    }
}
