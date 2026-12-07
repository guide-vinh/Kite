import CoreKit
import Foundation
@testable import Kite

/// The menu bar panel's render states (`MenuBarPanelSnapshotTests`): a view model over a fake source on fixed clocks,
/// so each row's time reads the same in every render. Neutral, invented project names.
@MainActor
struct MenuBarPanelFixture {
    let viewModel: MenuBarSessionsViewModel

    private static let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)
    private static let lighthouse = URL(filePath: "/Developer/lighthouse", directoryHint: .isDirectory)
    private static let orchard = URL(filePath: "/Developer/orchard", directoryHint: .isDirectory)
    private static let hub = URL(filePath: "/Developer/Hub", directoryHint: .isDirectory)
    private static let wall = Date(timeIntervalSinceReferenceDate: 800_000_000)
    static let longBranch = "feature/typed-settings-keys-and-a-migration-for-old-values"

    /// - Parameter usage: the account usage; `nil`: none reported.
    init(state: MenuBarPanelSnapshotTests.State, usage: AccountUsageViewModel? = nil) {
        let now = ContinuousClock.now
        let source = FakeMenuBarSessionSource()
        source.menuBarProjects = Self.projects(state, now: now)
        let front: URL? = state == .empty ? nil : Self.harbor
        source.startable = [Self.harbor]
        viewModel = MenuBarSessionsViewModel(
            source: source, store: FakeSettingsStore(), usage: usage, clock: { now }, wallClock: { Self.wall },
            frontProject: { front }, openTarget: { _ in }, openApp: {}, startDetection: {}
        )
    }

    private static func agentTab(
        _ title: String, _ agent: TerminalAgentKind, _ state: TerminalAgentState, bell: Bool, minutes: Int,
        now: ContinuousClock.Instant
    ) -> MenuBarTabFacts {
        MenuBarTabFacts(
            tabID: UUID(), title: title, agent: agent, agentState: state, bellMarked: bell,
            stateSince: now - .seconds(minutes * 60 + 5), seenSince: nil
        )
    }

    private static func projects(_ state: MenuBarPanelSnapshotTests.State, now: ContinuousClock.Instant)
        -> [MenuBarProjectFacts]
    {
        let tab = { (title: String, state: TerminalAgentState, bell: Bool, minutes: Int) in
            agentTab(title, .claude, state, bell: bell, minutes: minutes, now: now)
        }
        switch state {
        case .empty:
            return []
        case .one:
            return [MenuBarProjectFacts(url: harbor, name: "harbor", branch: "main", agentTabs: [
                tab("Fix the login redirect", .working(progress: nil), false, 2),
            ])]
        case .mixed:
            return [
                // POL1: a Codex row (its own mark) working for under a minute (the "now" time).
                MenuBarProjectFacts(url: harbor, name: "harbor", branch: "main", agentTabs: [
                    tab("Fix the login redirect", .working(progress: 40), false, 2),
                    agentTab("Port the parser", .codex, .working(progress: nil), bell: false, minutes: 0, now: now),
                    tab("Review the test plan", .needsAttention, false, 7),
                ]),
                MenuBarProjectFacts(url: lighthouse, name: "lighthouse", branch: "release/2.4", agentTabs: [
                    tab("Write the release notes", .idle, false, 65),
                    tab("Rename the settings keys", .idle, true, 0),
                ]),
            ]
        case .many:
            let states: [TerminalAgentState] = [.working(progress: nil), .idle, .needsAttention, .working(progress: 75)]
            return [(harbor, "harbor"), (lighthouse, "lighthouse"), (orchard, "orchard")].map { url, name in
                MenuBarProjectFacts(url: url, name: name, branch: "main", agentTabs: states.enumerated().map {
                    tab("Task \($0 + 1) in \(name): tidy the parser tests", $1, false, $0 * 9)
                })
            }
        case .screenshot:
            return screenshot(now: now)
        case .states:
            return MenuBarPanelStatesFixture.projects(now: now, wall: wall, branch: longBranch)
        }
    }

    /// The PO's screenshot (2026-11-21): glyph titles, a title equal to its project, no state change and the same
    /// seen time on every row, no facts from the tool's files (the "none" reader).
    private static func screenshot(now: ContinuousClock.Instant) -> [MenuBarProjectFacts] {
        let seen = now - .seconds(4 * 60 + 5)
        let tab = { (title: String, session: String?, outputSeconds: Int?) in
            MenuBarTabFacts(
                tabID: UUID(), title: title, sessionName: session, agent: .claude, agentState: .idle,
                bellMarked: false, stateSince: nil, seenSince: seen,
                lastOutputAt: outputSeconds.map { now - .seconds($0) }
            )
        }
        return [
            MenuBarProjectFacts(url: hub, name: "Hub", branch: "main", agentTabs: [tab("✳ Hub", "Hub", 1800)]),
            MenuBarProjectFacts(url: harbor, name: "harbor", branch: "main", agentTabs: [
                tab("◐ agent-review-the-parser", nil, 1),
                tab("✳ agent-write-tests", nil, 130),
                tab("◑", "Supervisor", nil),
            ]),
        ]
    }
}
