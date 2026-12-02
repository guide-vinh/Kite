import CoreKit
import Foundation
@testable import Kite
import Testing

/// HUBINTRO, the hub window's one-time hint (`TerminalTabsViewModel+CoordinatorHint`): shown when the coordinator
/// starts, until dismissed; once dismissed never again (another workspace, a later launch). And the coordinator tab's
/// state for the rail's tile.
@MainActor
struct TerminalCoordinatorHintTests {
    private static let line = "claude --name agent-tong --add-dir /projects/app"
    private let fixture = TerminalTestFixture()

    @Test func theHintShowsWhenTheCoordinatorStarts() async {
        let viewModel = await fixture.makeActivatedViewModel()
        #expect(!viewModel.showsCoordinatorHint)
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(viewModel.showsCoordinatorHint)
    }

    @Test func aDismissedHintNeverShowsAgain() async {
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startCoordinatorSession(line: Self.line)
        viewModel.dismissCoordinatorHint()
        #expect(!viewModel.showsCoordinatorHint)
        #expect(fixture.settings.value(for: AppSettings.coordinatorHubHintDismissed))
        await viewModel.startCoordinatorSession(line: Self.line)
        #expect(!viewModel.showsCoordinatorHint)
        let later = await fixture.makeActivatedViewModel()
        await later.startCoordinatorSession(line: Self.line)
        #expect(!later.showsCoordinatorHint)
    }

    @Test func aPlainAISessionShowsNoHint() async {
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.openTab(workingDirectory: nil)
        #expect(!viewModel.showsCoordinatorHint)
    }

    /// The tile shows the coordinator only while Claude Code runs in its tab (the rail's probe).
    @Test func theTileStateFollowsTheCoordinatorTab() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        #expect(viewModel.coordinatorTileState == nil)
        await viewModel.startCoordinatorSession(line: Self.line)
        let tab = try #require(viewModel.coordinatorTab)
        #expect(viewModel.coordinatorTileState == CoordinatorTileState.none)
        viewModel.claudeTabIDs = [tab.id]
        #expect(viewModel.coordinatorTileState == .running)
        viewModel.claudeTabIDs = []
        viewModel.codexTabIDs = [tab.id]
        #expect(viewModel.coordinatorTileState == CoordinatorTileState.none, "only Claude Code is the coordinator")
    }
}
