import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 51, pure: the snapshot's groups and order, a bell as "needs you", the icon's precedence and each row's time.
struct MenuBarSessionsSnapshotTests {
    private static let start = ContinuousClock.now
    private let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)
    private let meadow = URL(filePath: "/Developer/meadow", directoryHint: .isDirectory)
    private let lantern = URL(filePath: "/Developer/lantern", directoryHint: .isDirectory)

    private static func tab(
        _ title: String, agent: TerminalAgentKind = .claude, state: TerminalAgentState = .idle, bell: Bool = false,
        stateAt: Int? = nil, seenAt: Int? = nil
    ) -> MenuBarTabFacts {
        MenuBarTabFacts(
            tabID: UUID(), title: title, agent: agent, agentState: state, bellMarked: bell,
            stateSince: stateAt.map { start + .seconds($0) }, seenSince: seenAt.map { start + .seconds($0) }
        )
    }

    @Test func groupsFollowTheRailOrderAndRowsTheTabOrder() {
        let snapshot = MenuBarSessionsSnapshot(projects: [
            MenuBarProjectFacts(url: meadow, name: "meadow", agentTabs: [Self.tab("b"), Self.tab("a", agent: .codex)]),
            MenuBarProjectFacts(url: lantern, name: "lantern", agentTabs: []),
            MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [Self.tab("c")]),
        ])
        #expect(snapshot.groups.map(\.projectName) == ["meadow", "harbor"], "a project without an agent has no group")
        #expect(snapshot.groups[0].rows.map(\.title) == ["b", "a"])
        #expect(snapshot.groups[0].rows.map(\.agent) == [.claude, .codex])
        #expect(snapshot.rows.map(\.projectURL) == [meadow, meadow, harbor])
        let row = snapshot.groups[1].rows[0]
        #expect(row.target == TerminalNotificationTarget(project: harbor, tab: row.tabID))
        #expect(MenuBarSessionsSnapshot(projects: []).isEmpty)
    }

    @Test func aBellMarkReadsNeedsYou() {
        #expect(MenuBarSessionState(agentState: .idle, bellMarked: true) == .needsYou)
        #expect(MenuBarSessionState(agentState: .working(progress: 20), bellMarked: true) == .needsYou)
        #expect(MenuBarSessionState(agentState: .needsAttention, bellMarked: false) == .needsYou)
        #expect(MenuBarSessionState(agentState: .working(progress: 20), bellMarked: false) == .working(progress: 20))
        #expect(MenuBarSessionState(agentState: .idle, bellMarked: false) == .idle)
    }

    @Test func theIconShowsNeedsYouThenWorkingThenIdle() {
        let icon = { (tabs: [MenuBarTabFacts]) in
            MenuBarSessionsSnapshot(projects: [MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: tabs)])
                .iconState
        }
        #expect(icon([]) == .idle)
        #expect(icon([Self.tab("a")]) == .idle)
        #expect(icon([Self.tab("a"), Self.tab("b", state: .working(progress: nil))]) == .working)
        #expect(icon([Self.tab("a", state: .working(progress: nil)), Self.tab("b", bell: true)]) == .attention)
        let needsYouAndWorking = [Self.tab("a", state: .needsAttention), Self.tab("b", state: .working(progress: 5))]
        #expect(icon(needsYouAndWorking) == .attention)
    }

    @Test func theTimeIsTheStateChangeOrElseWhenTheAgentWasSeen() {
        let row = { (tab: MenuBarTabFacts) in
            MenuBarSessionRow(project: MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [tab]), tab: tab)
        }
        #expect(row(Self.tab("a", seenAt: 5)).since == Self.start + .seconds(5), "no state change yet")
        #expect(row(Self.tab("a", stateAt: 40, seenAt: 5)).since == Self.start + .seconds(40))
        #expect(
            row(Self.tab("a", stateAt: 2, seenAt: 5)).since == Self.start + .seconds(5),
            "a change from before the agent ran does not count"
        )
        #expect(row(Self.tab("a", stateAt: 9)).since == Self.start + .seconds(9))
        #expect(row(Self.tab("a")).since == nil)
    }

    @Test func needsYouIsCounted() {
        let snapshot = MenuBarSessionsSnapshot(projects: [
            MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [Self.tab("a", bell: true), Self.tab("b")]),
            MenuBarProjectFacts(url: meadow, name: "meadow", agentTabs: [Self.tab("c", state: .needsAttention)]),
        ])
        #expect(snapshot.needsYouCount == 2)
        #expect(snapshot.rows.count == 3)
    }
}
