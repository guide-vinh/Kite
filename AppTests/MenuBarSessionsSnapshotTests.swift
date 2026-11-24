import CoreKit
import Foundation
@testable import Kite
import Testing

/// Steps 51, 52, pure: the snapshot's groups and order (needing rows first), a bell as "needs you", the icon's
/// precedence, each row's time, the clean name and the header that would only repeat its row.
struct MenuBarSessionsSnapshotTests {
    private static let start = ContinuousClock.now
    private static let moment = MenuBarMoment(instant: start, date: Date(timeIntervalSinceReferenceDate: 0))
    private let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)
    private let meadow = URL(filePath: "/Developer/meadow", directoryHint: .isDirectory)
    private let lantern = URL(filePath: "/Developer/lantern", directoryHint: .isDirectory)

    private static func tab(
        _ title: String, agent: TerminalAgentKind = .claude, state: TerminalAgentState = .idle, bell: Bool = false,
        stateAt: Int? = nil, seenAt: Int? = nil, facts: AgentSessionFacts? = nil
    ) -> MenuBarTabFacts {
        MenuBarTabFacts(
            tabID: UUID(), title: title, agent: agent, agentState: state, bellMarked: bell,
            stateSince: stateAt.map { start + .seconds($0) }, seenSince: seenAt.map { start + .seconds($0) },
            facts: facts
        )
    }

    private static func snapshot(_ projects: [MenuBarProjectFacts]) -> MenuBarSessionsSnapshot {
        MenuBarSessionsSnapshot(projects: projects, moment: moment)
    }

    @Test func groupsFollowTheRailOrderAndRowsTheTabOrder() {
        let snapshot = Self.snapshot([
            MenuBarProjectFacts(url: meadow, name: "meadow", agentTabs: [Self.tab("b"), Self.tab("a", agent: .codex)]),
            MenuBarProjectFacts(url: lantern, name: "lantern", agentTabs: []),
            MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [Self.tab("c")]),
        ])
        #expect(snapshot.groups.map(\.projectName) == ["meadow", "harbor"], "a project without an agent has no group")
        #expect(snapshot.groups[0].rows.map(\.name) == ["b", "a"])
        #expect(snapshot.groups[0].rows.map(\.agent) == [.claude, .codex])
        #expect(snapshot.rows.map(\.projectURL) == [meadow, meadow, harbor])
        let row = snapshot.groups[1].rows[0]
        #expect(row.target == TerminalNotificationTarget(project: harbor, tab: row.tabID))
        #expect(Self.snapshot([]).isEmpty)
    }

    @Test func rowsThatNeedTheUserSortFirstAndKeepTheirTargets() {
        let idle = Self.tab("idle")
        let waiting = Self.tab("waiting", facts: AgentSessionFacts(status: .waiting(.permission)))
        let failed = Self.tab("failed", facts: AgentSessionFacts(status: .failed))
        let working = Self.tab("working", state: .working(progress: nil))
        let snapshot = Self.snapshot([
            MenuBarProjectFacts(url: meadow, name: "meadow", agentTabs: [working, idle]),
            MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [idle, waiting, Self.tab("x"), failed]),
        ])
        #expect(snapshot.groups.map(\.projectName) == ["harbor", "meadow"], "the group with a needing row first")
        #expect(snapshot.groups[0].rows.map(\.name) == ["waiting", "failed", "idle", "x"], "stable inside each part")
        #expect(snapshot.groups[1].rows.map(\.name) == ["working", "idle"], "no needing row: tab order")
        let first = snapshot.rows[0]
        #expect(first.tabID == waiting.tabID)
        #expect(first.target == TerminalNotificationTarget(project: harbor, tab: waiting.tabID))
        #expect(snapshot.needsYouCount == 2, "Error counts as needing the user")
    }

    @Test func aBellMarkReadsNeedsYou() {
        let state = { (agentState: TerminalAgentState, bell: Bool) in
            MenuBarSessionRules.state(
                of: Self.tab("t", state: agentState, bell: bell), glyph: nil, now: Self.start
            )
        }
        #expect(state(.idle, true) == .needsYou(reason: nil))
        #expect(state(.working(progress: 20), true) == .needsYou(reason: nil))
        #expect(state(.needsAttention, false) == .needsYou(reason: nil))
        #expect(state(.working(progress: 20), false) == .working(progress: 20))
        #expect(state(.idle, false) == .idle)
    }

    @Test func theIconShowsNeedsYouThenWorkingThenIdle() {
        let icon = { (tabs: [MenuBarTabFacts]) in
            Self.snapshot([MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: tabs)]).iconState
        }
        #expect(icon([]) == .idle)
        #expect(icon([Self.tab("a")]) == .idle)
        #expect(icon([Self.tab("a"), Self.tab("b", state: .working(progress: nil))]) == .working)
        #expect(icon([Self.tab("a", state: .working(progress: nil)), Self.tab("b", bell: true)]) == .attention)
        let needsYouAndWorking = [Self.tab("a", state: .needsAttention), Self.tab("b", state: .working(progress: 5))]
        #expect(icon(needsYouAndWorking) == .attention)
        #expect(icon([Self.tab("a", facts: AgentSessionFacts(status: .failed))]) == .attention, "an error")
    }

    @Test func theTimeIsTheStateChangeOrElseWhenTheAgentWasSeen() {
        let since = { (tab: MenuBarTabFacts) in
            Self.snapshot([MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [tab])]).rows.first?.since
        }
        #expect(since(Self.tab("a", seenAt: 5)) == Self.start + .seconds(5), "no state change yet")
        #expect(since(Self.tab("a", stateAt: 40, seenAt: 5)) == Self.start + .seconds(40))
        #expect(
            since(Self.tab("a", stateAt: 2, seenAt: 5)) == Self.start + .seconds(5),
            "a change from before the agent ran does not count"
        )
        #expect(since(Self.tab("a", stateAt: 9)) == Self.start + .seconds(9))
        #expect(since(Self.tab("a")) == nil)
    }

    @Test func theHeaderIsLeftOutWhenItOnlyRepeatsItsRow() {
        let snapshot = Self.snapshot([
            MenuBarProjectFacts(url: harbor, name: "Hub", agentTabs: [Self.tab("✳ Hub")]),
            MenuBarProjectFacts(url: meadow, name: "meadow", agentTabs: [Self.tab("✳ fix the login")]),
            MenuBarProjectFacts(url: lantern, name: "lantern", agentTabs: [Self.tab("lantern"), Self.tab("b")]),
        ])
        #expect(snapshot.groups.map(\.showsHeader) == [false, true, true], "two rows keep the header")
        #expect(snapshot.headerCount == 2)
        #expect(snapshot.dividerCount == 0, "the header-less group is first")
        let after = Self.snapshot([
            MenuBarProjectFacts(url: meadow, name: "meadow", agentTabs: [Self.tab("✳ fix the login")]),
            MenuBarProjectFacts(url: harbor, name: "Hub", agentTabs: [Self.tab("✳ Hub")]),
        ])
        #expect((0 ..< 2).map(after.showsDivider(at:)) == [false, true], "a hairline parts it from the group above")
        #expect(after.dividerCount == 1)
        #expect(snapshot.rows.map(\.name) == ["Hub", "fix the login", "lantern", "b"], "glyphs stripped")
        let lower = Self.snapshot([MenuBarProjectFacts(url: harbor, name: "hub", agentTabs: [Self.tab("◐ Hub")])])
        #expect(lower.groups.first?.showsHeader == false, "compared without case")
    }

    @Test func aCustomNameWinsAndAGlyphOnlyTitleFallsBack() {
        let custom = MenuBarTabFacts(
            tabID: UUID(), title: "◐ refactor", customName: "Reviewer", agent: .claude, agentState: .idle,
            bellMarked: false, stateSince: nil, seenSince: nil
        )
        let glyphOnly = MenuBarTabFacts(
            tabID: UUID(), title: "✳", sessionName: "Supervisor", agent: .claude, agentState: .idle,
            bellMarked: false, stateSince: nil, seenSince: nil
        )
        let bare = Self.tab("◐", agent: .codex)
        let rows = Self.snapshot([
            MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [custom, glyphOnly, bare]),
        ]).rows
        #expect(rows.map(\.name) == ["Reviewer", "Supervisor", MenuBarSessionText.agentName(.codex)])
        #expect(rows[0].state == .working(progress: nil), "the glyph still counts under a custom name")
    }

    @Test func needsYouIsCounted() {
        let snapshot = Self.snapshot([
            MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [Self.tab("a", bell: true), Self.tab("b")]),
            MenuBarProjectFacts(url: meadow, name: "meadow", agentTabs: [Self.tab("c", state: .needsAttention)]),
        ])
        #expect(snapshot.needsYouCount == 2)
        #expect(snapshot.rows.count == 3)
    }
}
