import CoreKit
import Foundation
@testable import Kite
import Testing

/// G3: "Next session that needs you" over rows built by the shared snapshot: oldest first, unknown times last, ties in
/// rail and tab order, Working and Idle never in it, Error in; and the cycle from nil, a waiting row, the last row and
/// a row that does not wait.
struct SessionsNeedsYouOrderTests {
    private static let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)
    private static let meadow = URL(filePath: "/Developer/meadow", directoryHint: .isDirectory)
    private static let start = ContinuousClock.now
    private static let moment = MenuBarMoment(instant: start + .seconds(600), date: Date())

    private enum Kind {
        case needsYou, error, working, idle
    }

    /// A tab whose state changed `minutes` after `start` (`nil`: no time known).
    private static func tab(_ title: String, _ kind: Kind, minutes: Int?) -> MenuBarTabFacts {
        let since = minutes.map { start + .seconds($0 * 60) }
        let (state, facts): (TerminalAgentState, AgentSessionFacts?) = switch kind {
        case .needsYou: (.needsAttention, nil)
        case .error: (.idle, AgentSessionFacts(status: .failed))
        case .working: (.working(progress: nil), nil)
        case .idle: (.idle, nil)
        }
        return MenuBarTabFacts(
            tabID: UUID(), title: title, agent: .claude, agentState: state, bellMarked: false, stateSince: since,
            seenSince: nil, facts: facts
        )
    }

    private static func order(_ harbor: [MenuBarTabFacts], _ meadow: [MenuBarTabFacts] = []) -> SessionsNeedsYouOrder {
        let projects = [
            MenuBarProjectFacts(url: Self.harbor, name: "harbor", agentTabs: harbor),
            MenuBarProjectFacts(url: Self.meadow, name: "meadow", agentTabs: meadow),
        ]
        return SessionsNeedsYouOrder(rows: MenuBarSessionsSnapshot(projects: projects, moment: moment).rows)
    }

    private static func target(_ order: SessionsNeedsYouOrder, _ name: String) throws -> TerminalNotificationTarget {
        try #require(order.rows.first { $0.name == name }).target
    }

    // MARK: Order

    @Test func oldestFirstAcrossProjects() {
        let order = Self.order(
            [Self.tab("late", .needsYou, minutes: 5), Self.tab("early", .needsYou, minutes: 1)],
            [Self.tab("middle", .needsYou, minutes: 3)]
        )
        #expect(order.rows.map(\.name) == ["early", "middle", "late"])
    }

    @Test func unknownTimesComeLastInSnapshotOrder() {
        let order = Self.order(
            [Self.tab("unknown a", .needsYou, minutes: nil), Self.tab("known", .needsYou, minutes: 4)],
            [Self.tab("unknown b", .needsYou, minutes: nil)]
        )
        #expect(order.rows.map(\.name) == ["known", "unknown a", "unknown b"])
    }

    @Test func tiesKeepRailThenTabOrder() {
        let order = Self.order(
            [Self.tab("h1", .needsYou, minutes: 2), Self.tab("h2", .needsYou, minutes: 2)],
            [Self.tab("m1", .needsYou, minutes: 2)]
        )
        #expect(order.rows.map(\.name) == ["h1", "h2", "m1"])
    }

    @Test func workingAndIdleAreNeverInItErrorIs() {
        let order = Self.order([
            Self.tab("working", .working, minutes: 0), Self.tab("idle", .idle, minutes: 0),
            Self.tab("error", .error, minutes: 3), Self.tab("needs", .needsYou, minutes: 2),
        ])
        #expect(order.rows.map(\.name) == ["needs", "error"])
    }

    // MARK: Cycle

    @Test func fromNilTheFirst() {
        let order = Self.order([Self.tab("b", .needsYou, minutes: 2), Self.tab("a", .needsYou, minutes: 1)])
        #expect(order.next(after: nil)?.name == "a")
    }

    @Test func fromAWaitingRowTheNextAndFromTheLastTheFirst() throws {
        let order = Self.order([
            Self.tab("a", .needsYou, minutes: 1), Self.tab("b", .error, minutes: 2), Self.tab(
                "c",
                .needsYou,
                minutes: 3
            ),
        ])
        #expect(try order.next(after: Self.target(order, "a"))?.name == "b")
        #expect(try order.next(after: Self.target(order, "b"))?.name == "c")
        #expect(try order.next(after: Self.target(order, "c"))?.name == "a", "wraps")
    }

    @Test func fromARowThatDoesNotWaitTheFirst() {
        let tabs = [Self.tab("working", .working, minutes: 0), Self.tab("a", .needsYou, minutes: 1)]
        let order = Self.order(tabs)
        let working = TerminalNotificationTarget(project: Self.harbor, tab: tabs[0].tabID)
        #expect(order.next(after: working)?.name == "a")
        #expect(order.next(after: TerminalNotificationTarget(project: Self.harbor, tab: UUID()))?.name == "a")
    }

    @Test func oneWaitingRowStaysOnIt() throws {
        let order = Self.order([Self.tab("only", .needsYou, minutes: 1), Self.tab("idle", .idle, minutes: 0)])
        #expect(try order.next(after: Self.target(order, "only"))?.name == "only")
    }

    @Test func noneWaitingIsNil() {
        let order = Self.order([Self.tab("idle", .idle, minutes: 0)])
        #expect(order.isEmpty)
        #expect(order.next(after: nil) == nil)
    }
}
