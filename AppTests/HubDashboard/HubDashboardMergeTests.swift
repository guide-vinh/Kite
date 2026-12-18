import CoreKit
import Foundation
@testable import Kite
import Testing

/// HUBV2: the dashboard's rows merged from the files and the live tabs. The approved state order, live tab matching by
/// session name, and a project with a decision listed once (its card), never also as a Supervisor row.
@MainActor
struct HubDashboardMergeTests {
    private static let moment = MenuBarMoment(instant: .now, date: Date(timeIntervalSince1970: 1_000_000))
    private static let lighthouse = HubDashboardFixtures.home.appending(
        path: "code/lighthouse",
        directoryHint: .isDirectory
    )
    private static let harbor = URL(filePath: "/tmp/kite-tests/code/harbor", directoryHint: .isDirectory)

    private static func tab(
        _ session: String?,
        _ state: TerminalAgentState,
        title: String = "✳ Claude"
    ) -> MenuBarTabFacts {
        MenuBarTabFacts(
            tabID: UUID(), title: title, sessionName: session, agent: .claude, agentState: state, bellMarked: false,
            stateSince: nil, seenSince: nil
        )
    }

    private static func sources(statuses: [String: HubStatusRead] = [:]) -> HubDashboardSources {
        let hub = HubDashboardFixtures.hub
        return HubDashboardSources(
            hub: hub,
            projects: .success(HubProjectsFile.parse(
                HubDashboardFixtures.projects,
                hub: hub,
                home: HubDashboardFixtures.home
            )),
            ledger: .success(HubLedgerFile.parse(HubDashboardFixtures.ledger)),
            statuses: statuses, readAt: moment.date
        )
    }

    private static func snapshot(
        statuses: [String: HubStatusRead] = [:], live: [MenuBarProjectFacts] = []
    ) -> HubDashboardSnapshot {
        HubDashboardSnapshot(
            sources: sources(statuses: statuses), live: HubLiveSessions(projects: live, moment: moment),
            calendar: Calendar(identifier: .gregorian)
        )
    }

    @Test(arguments: [
        (HubStatusState?.some(.blocked), MenuBarSessionState?.some(.working(progress: 10)), HubSupervisorState.blocked),
        (.waitingForUser, nil, .needsYou),
        (.running, .needsYou(reason: nil), .needsYou),
        (.running, .error, .needsYou),
        (.running, .working(progress: 60), .working(progress: 60)),
        (.running, nil, .notOpen),
        (nil, nil, .notOpen),
        (.idle, .idle, .idle),
        (.other, .idle, .idle),
    ])
    func stateFollowsTheApprovedOrder(
        status: HubStatusState?,
        live: MenuBarSessionState?,
        expected: HubSupervisorState
    ) {
        #expect(HubSupervisorState.state(status: status, live: live) == expected)
    }

    @Test func aProjectWithADecisionIsACardAndNotARow() {
        let snapshot = Self.snapshot()
        #expect(snapshot.decisionRows.map(\.name) == ["lighthouse"])
        #expect(snapshot.supervisorRows.map(\.name) == ["harbor", "orchard"])
        #expect(Set(snapshot.decisionRows.map(\.id)).isDisjoint(with: snapshot.supervisorRows.map(\.id)))
    }

    @Test func theSameDecisionInLedgerAndStatusIsOneQuestion() {
        let status = HubStatusFile.parse(HubDashboardFixtures.status)
        let snapshot = Self.snapshot(statuses: ["lighthouse": .loaded(status, modified: nil)])
        #expect(snapshot.decisionRows.first?.decisions == ["Push 2.4 to main?"])
    }

    @Test func aDecisionOnlyInStatusMakesACardToo() {
        let status = HubStatusFile.parse("state: running\ndecisions waiting: Relax two snapshot tolerances?")
        let snapshot = Self.snapshot(statuses: ["harbor": .loaded(status, modified: nil)])
        #expect(snapshot.decisionRows.map(\.name) == ["lighthouse", "harbor"])
        #expect(snapshot.supervisorRows.map(\.name) == ["orchard"])
    }

    @Test func liveTabsMatchBySessionNameAnywhereElseByNameInTheFolder() {
        let anywhere = MenuBarProjectFacts(
            url: URL(filePath: "/tmp/kite-tests/elsewhere"), name: "elsewhere", branch: "main",
            agentTabs: [Self.tab("lighthouse", .working(progress: 40))]
        )
        let folder = MenuBarProjectFacts(
            url: Self.harbor, name: "harbor", branch: "feat/stream-parser",
            agentTabs: [Self.tab(nil, .idle, title: "harbor-sup"), Self.tab(CoordinatorHub.sessionName, .idle)]
        )
        let snapshot = Self.snapshot(live: [anywhere, folder])
        let rows = Dictionary(uniqueKeysWithValues: snapshot.rows.map { ($0.name, $0) })
        #expect(rows["lighthouse"]?.state == .working(progress: 40))
        #expect(rows["lighthouse"]?.branch == "main")
        #expect(rows["harbor"]?.state == .idle)
        #expect(rows["harbor"]?.session?.project == Self.harbor)
        #expect(rows["orchard"]?.state == .notOpen)
        #expect(rows["orchard"]?.session == nil)
    }

    @Test func aPickedCoordinatorTabIsNeverASupervisor() {
        let tab = MenuBarTabFacts(
            tabID: UUID(), title: "harbor-sup", agent: .claude, agentState: .idle, bellMarked: false,
            stateSince: nil, seenSince: nil, isCoordinator: true
        )
        let snapshot = Self.snapshot(live: [MenuBarProjectFacts(url: Self.harbor, name: "harbor", agentTabs: [tab])])
        #expect(snapshot.rows.first { $0.name == "harbor" }?.session == nil)
    }

    @Test func theCoordinatorsOwnTabIsNeverASupervisor() {
        let text = "| project | session name | path |\n|---|---|---|\n| hub | \(CoordinatorHub.sessionName) | /tmp/h |\n"
        let hub = HubDashboardFixtures.hub
        let sources = HubDashboardSources(
            hub: hub, projects: .success(HubProjectsFile.parse(text, hub: hub, home: HubDashboardFixtures.home)),
            ledger: .failure(HubFileFailure(problem: .missing)), statuses: [:], readAt: Self.moment.date
        )
        let live = [MenuBarProjectFacts(
            url: hub,
            name: "hub",
            agentTabs: [Self.tab(CoordinatorHub.sessionName, .idle)]
        )]
        let snapshot = HubDashboardSnapshot(
            sources: sources, live: HubLiveSessions(projects: live, moment: Self.moment), calendar: .current
        )
        #expect(snapshot.rows.first?.state == .notOpen)
        #expect(snapshot.ledgerProblem == .missing)
    }

    @Test func rowsCarryStatusLedgerAndReasons() throws {
        let modified = Date(timeIntervalSince1970: 999_000)
        let status = HubStatusFile
            .parse("state: blocked\ndoing: Two snapshot tests fail\nbranch: fix/snapshots\ndirect: PO")
        let snapshot = Self.snapshot(statuses: [
            "harbor": .loaded(status, modified: modified), "orchard": .problem(.folderMissing),
        ])
        let harbor = try #require(snapshot.rows.first { $0.name == "harbor" })
        #expect(harbor.state == .blocked)
        #expect(harbor.doing == "Two snapshot tests fail")
        #expect(harbor.taskID == "T-22")
        #expect(harbor.taskTitle == "Parser port")
        #expect(harbor.branch == "fix/snapshots")
        #expect(harbor.updated == modified)
        #expect(harbor.isDirect)
        let orchard = try #require(snapshot.rows.first { $0.name == "orchard" })
        #expect(orchard.problem == .folderMissing)
        #expect(orchard.doing == "queued")
    }

    @Test func linesNotUnderstoodAndStrayLedgerLinesAreKept() {
        let snapshot = Self.snapshot()
        #expect(snapshot.otherLines == [
            "| | stray | ~/code/stray | | | |", "| broken row | only two |",
            "tidewater · T-17 Settings migration · done",
        ])
    }

    @Test func countsEveryRowOnce() {
        let snapshot = Self.snapshot()
        #expect(snapshot.count(.notOpen) == 3)
        #expect(HubSupervisorState.Kind.allCases.map(snapshot.count).reduce(0, +) == snapshot.rows.count)
    }

    @Test func aMissingProjectsFileIsAReason() {
        let sources = HubDashboardSources(
            hub: HubDashboardFixtures.hub, projects: .failure(HubFileFailure(problem: .tooLarge)),
            ledger: .success(HubLedgerFile(entries: [])), statuses: [:], readAt: Self.moment.date
        )
        let snapshot = HubDashboardSnapshot(sources: sources, live: .none, calendar: .current)
        #expect(snapshot.projectsProblem == .tooLarge)
        #expect(snapshot.rows.isEmpty)
    }
}
