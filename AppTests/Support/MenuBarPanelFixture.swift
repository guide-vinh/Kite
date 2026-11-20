import CoreKit
import Foundation
@testable import Kite

/// The menu bar panel's render states (`MenuBarPanelSnapshotTests`): a view model over a fake source on a fixed clock,
/// so each row's time reads the same in every render. Neutral, invented project names.
@MainActor
struct MenuBarPanelFixture {
    let viewModel: MenuBarSessionsViewModel

    private static let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)
    private static let lighthouse = URL(filePath: "/Developer/lighthouse", directoryHint: .isDirectory)
    private static let orchard = URL(filePath: "/Developer/orchard", directoryHint: .isDirectory)

    init(state: MenuBarPanelSnapshotTests.State) {
        let now = ContinuousClock.now
        let source = FakeMenuBarSessionSource()
        source.menuBarProjects = Self.projects(state, now: now)
        let front: URL? = state == .empty ? nil : Self.harbor
        source.startable = [Self.harbor]
        viewModel = MenuBarSessionsViewModel(
            source: source, store: FakeSettingsStore(), clock: { now }, frontProject: { front },
            openTarget: { _ in }, openApp: {}, startDetection: {}
        )
    }

    private static func projects(_ state: MenuBarPanelSnapshotTests.State, now: ContinuousClock.Instant)
        -> [MenuBarProjectFacts]
    {
        let tab = { (title: String, state: TerminalAgentState, bell: Bool, minutes: Int) in
            MenuBarTabFacts(
                tabID: UUID(), title: title, agent: .claude, agentState: state, bellMarked: bell,
                stateSince: now - .seconds(minutes * 60 + 5), seenSince: nil
            )
        }
        switch state {
        case .empty:
            return []
        case .one:
            return [MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [
                tab("Fix the login redirect", .working(progress: nil), false, 2),
            ])]
        case .mixed:
            return [
                MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [
                    tab("Fix the login redirect", .working(progress: 40), false, 2),
                    tab("Review the test plan", .needsAttention, false, 7),
                ]),
                MenuBarProjectFacts(url: lighthouse, name: "lighthouse", agentTabs: [
                    tab("Write the release notes", .idle, false, 65),
                    tab("Rename the settings keys", .idle, true, 0),
                ]),
            ]
        case .many:
            let states: [TerminalAgentState] = [.working(progress: nil), .idle, .needsAttention, .working(progress: 75)]
            return [(harbor, "harbor"), (lighthouse, "lighthouse"), (orchard, "orchard")].map { url, name in
                MenuBarProjectFacts(url: url, name: name, agentTabs: states.enumerated().map { index, agentState in
                    tab("Task \(index + 1) in \(name): tidy the parser tests", agentState, false, index * 9)
                })
            }
        }
    }
}
