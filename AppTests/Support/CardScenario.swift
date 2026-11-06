import AppKit
import CoreKit
@testable import Kite
import Testing

/// A card that can open over another (`CardsCloseEachOtherTests`).
enum CardOpener: CaseIterable, Sendable {
    case searchEverywhere, findInFiles, goToLine, recentFiles, projectSwitcher
}

/// The real view models in the real window, with two changed files and a list of branches, and the steps the card
/// tests share.
@MainActor
protocol CardScenario {}

private let cardStatus = GitStatusFactory.status(changes: [
    GitStatusFactory.change("m.txt", worktree: .modified),
    GitStatusFactory.change("n.txt", worktree: .modified),
], root: SnapshotProject.root)

extension CardScenario {
    func hosted() async throws -> ProjectSwitcherWindow {
        let hosted = try await ProjectSwitcherWindow.make(gitStatus: cardStatus)
        let workspace = hosted.workspace
        workspace.hostsWindow = { [window = hosted.window] in $0 == ObjectIdentifier(window) }
        hosted.tool.project.fixture.branches.setBranches(.success(BranchSnapshotWindow.branches))
        #expect(await Poll.until {
            workspace.branchPopup.isAvailable && workspace.changes.presentation != nil
                && workspace.editorTabs.activeEditor?.document?.buffer != nil
        })
        return hosted
    }

    func open(_ opener: CardOpener, in hosted: ProjectSwitcherWindow) {
        let workspace = hosted.workspace
        switch opener {
        case .searchEverywhere: workspace.showSearchEverywhere(.all)
        case .findInFiles: workspace.showFindInFiles()
        case .goToLine: workspace.showGoToLine()
        case .recentFiles: workspace.showRecentFiles()
        case .projectSwitcher:
            let window = hosted.window
            ProjectSwitcherOpener(switcher: hosted.viewModel, keyWindow: { window }, modalWindow: { nil })
                .toggle(in: workspace, presenter: hosted.fixture.presenter)
        }
    }

    func isUp(_ opener: CardOpener, in hosted: ProjectSwitcherWindow) -> Bool {
        let workspace = hosted.workspace
        return switch opener {
        case .searchEverywhere: workspace.searchEverywhere.isPresented
        case .findInFiles: workspace.findPopup.isPresented
        case .goToLine: workspace.goToLine.isPresented
        case .recentFiles: workspace.quickOpen.isPresented
        case .projectSwitcher: hosted.viewModel.isPresented(in: workspace.project.url)
        }
    }

    func openPopup(in hosted: ProjectSwitcherWindow) async {
        let popup = hosted.workspace.branchPopup
        popup.present()
        await popup.loadTask?.value
        #expect(popup.isPresented)
    }

    func askDiscard(in hosted: ProjectSwitcherWindow) async {
        let changes = hosted.workspace.changes
        changes.requestDiscard(changes.presentation?.rows(in: .unstaged) ?? [])
        await changes.waitUntilCountsLoad()
    }

    func expectNothingDiscarded(in hosted: ProjectSwitcherWindow) async {
        await hosted.workspace.changes.waitUntilIdle()
        #expect(await hosted.tool.project.fixture.index.calls.isEmpty)
        #expect(await hosted.tool.project.fixture.fileOperator.calls.isEmpty)
    }

    /// The popup on the refused card of a switch to the selected row.
    func refuse(in hosted: ProjectSwitcherWindow) async {
        hosted.tool.project.fixture.branches.setSwitchFailure(.wouldOverwrite(files: ["m.txt"]))
        await openPopup(in: hosted)
        let popup = hosted.workspace.branchPopup
        popup.confirm()
        await popup.waitUntilOperationEnds()
    }
}
