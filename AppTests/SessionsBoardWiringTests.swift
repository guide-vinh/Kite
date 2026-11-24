import Foundation
@testable import Kite
import Testing

/// G3: the composition root owns one sessions board view model over the registry, and the agent tabs' facts are
/// wanted while the menu bar icon is shown or a board is visible.
@MainActor
struct SessionsBoardWiringTests {
    private let underTest = [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]

    @Test func theEnvironmentOwnsTheBoard() {
        let environment = AppEnvironment(processEnvironment: underTest)
        #expect(environment.sessionsBoard.rows.isEmpty, "no project open")
        #expect(!environment.sessionsBoard.hasSessionNeedingYou)
        #expect(!environment.sessionsBoard.nextNeedingYou())
    }

    @Test func factsAreWantedWhileABoardIsVisible() throws {
        let environment = AppEnvironment(processEnvironment: underTest)
        let feed = try #require(environment.workspaces.agentFacts)
        let board = environment.sessionsBoard
        environment.menuBar.viewModel.isShown = false
        #expect(!feed.isWanted())
        board.boardAppeared()
        #expect(feed.isWanted(), "the board's context column needs them")
        board.boardAppeared()
        board.boardDisappeared()
        #expect(feed.isWanted(), "one board is still visible")
        board.boardDisappeared()
        #expect(!feed.isWanted())
        environment.menuBar.viewModel.isShown = true
        #expect(feed.isWanted())
    }
}
