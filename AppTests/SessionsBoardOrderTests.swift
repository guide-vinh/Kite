import CoreKit
import Foundation
@testable import Kite
import Testing

/// D1 (2026-12-06): the board's rows are flat, every waiting row (Needs you, Error) first, then the rest, each part in
/// the shared snapshot's order; an Idle row never sits between two waiting rows; the menu bar keeps its per-project
/// groups.
struct SessionsBoardOrderTests {
    private static let alder = URL(filePath: "/Developer/alder", directoryHint: .isDirectory)
    private static let birch = URL(filePath: "/Developer/birch", directoryHint: .isDirectory)
    private static let moment = MenuBarMoment(instant: ContinuousClock.now, date: Date())

    private enum Kind {
        case needsYou, error, working, idle
    }

    private static func tab(_ title: String, _ kind: Kind) -> MenuBarTabFacts {
        let (state, facts): (TerminalAgentState, AgentSessionFacts?) = switch kind {
        case .needsYou: (.needsAttention, nil)
        case .error: (.idle, AgentSessionFacts(status: .failed))
        case .working: (.working(progress: nil), nil)
        case .idle: (.idle, nil)
        }
        return MenuBarTabFacts(
            tabID: UUID(), title: title, agent: .claude, agentState: state, bellMarked: false, stateSince: nil,
            seenSince: nil, facts: facts
        )
    }

    private static func snapshot(_ alder: [MenuBarTabFacts], _ birch: [MenuBarTabFacts]) -> MenuBarSessionsSnapshot {
        MenuBarSessionsSnapshot(projects: [
            MenuBarProjectFacts(url: Self.alder, name: "alder", agentTabs: alder),
            MenuBarProjectFacts(url: Self.birch, name: "birch", agentTabs: birch),
        ], moment: moment)
    }

    /// The live check's R1/R2 case: alder runs gamma (waits) and alpha (idle), birch runs beta (waits).
    private static let mixed = snapshot(
        [tab("alpha", .idle), tab("gamma", .needsYou)], [tab("beta", .needsYou)]
    )

    /// Every state in both projects, waiting and other rows mixed.
    private static let everyState = snapshot(
        [tab("a idle", .idle), tab("a wait", .needsYou), tab("a work", .working), tab("a error", .error)],
        [tab("b work", .working), tab("b wait", .needsYou), tab("b idle", .idle)]
    )

    @Test func everyWaitingRowComesFirstAcrossProjects() {
        let rows = SessionsBoardOrder.rows(Self.mixed.rows)
        #expect(rows.map(\.name) == ["gamma", "beta", "alpha"])
    }

    @Test func anIdleRowNeverSitsBetweenTwoWaitingRows() {
        let snapshot = Self.everyState
        let waits = SessionsBoardOrder.rows(snapshot.rows).map(\.state.needsUser)
        let firstRest = waits.firstIndex(of: false) ?? waits.count
        #expect(!waits[..<firstRest].contains(false))
        #expect(!waits[firstRest...].contains(true), "no waiting row after a row that does not wait")
        #expect(firstRest == 3, "a wait, a error, b wait")
    }

    @Test func eachPartKeepsTheSnapshotsOrder() {
        let snapshot = Self.everyState
        let rows = SessionsBoardOrder.rows(snapshot.rows)
        #expect(rows.map(\.name) == ["a wait", "a error", "b wait", "a idle", "a work", "b work", "b idle"])
        #expect(rows.filter(\.state.needsUser) == snapshot.rows.filter(\.state.needsUser))
        #expect(rows.filter { !$0.state.needsUser } == snapshot.rows.filter { !$0.state.needsUser })
    }

    @Test func nothingWaitingKeepsTheSnapshotsOrder() {
        let snapshot = Self.snapshot(
            [Self.tab("a idle", .idle), Self.tab("a work", .working)], [Self.tab("b idle", .idle)]
        )
        #expect(SessionsBoardOrder.rows(snapshot.rows) == snapshot.rows)
        #expect(SessionsBoardOrder.rows([]).isEmpty)
    }

    @Test func theMenuBarKeepsItsPerProjectGroups() {
        let snapshot = Self.mixed
        #expect(snapshot.groups.map(\.projectName) == ["alder", "birch"])
        #expect(snapshot.rows.map(\.name) == ["gamma", "alpha", "beta"], "grouped: alder's idle alpha before beta")
    }
}
