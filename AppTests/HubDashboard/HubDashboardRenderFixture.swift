import CoreKit
import Foundation
@testable import Kite
import os

/// The Coordinator dashboard's render fixture (HUBV2): five invented projects as the approved mockup had them, two
/// waiting on a decision (one blocked), one working at 60 %, one idle, one not open; ages from a fixed clock.
@MainActor
enum HubDashboardRenderFixture {
    static let now = Date(timeIntervalSince1970: 1_800_000_000)
    static let hub = URL(filePath: "/tmp/kite-tests/Kite Hub", directoryHint: .isDirectory)
    private static let code = URL(filePath: "/tmp/kite-tests/code", directoryHint: .isDirectory)

    private static let projects = """
    | project | session name | path |
    |---|---|---|
    | lighthouse | lighthouse | /tmp/kite-tests/code/lighthouse |
    | field-notes | field-notes | /tmp/kite-tests/code/field-notes |
    | harbor | harbor | /tmp/kite-tests/code/harbor |
    | tidewater | tidewater | /tmp/kite-tests/code/tidewater |
    | orchard | orchard | /tmp/kite-tests/code/orchard |
    """

    private static let ledger = """
    | project | task | status | last report | decisions waiting |
    |---|---|---|---|---|
    | lighthouse | T-21 Release 2.4 | running | gate exit 0 | Push 2.4 to main? The gate record says exit 0. |
    | field-notes | T-19 Snapshot fix | blocked | two snapshot tests fail | Relax two snapshot tolerances, or fix the renders first? |
    | harbor | T-22 Parser port | running | parser 60% | |
    | tidewater | T-17 Settings migration | done | | |
    | orchard | T-23 CSV export | queued | | |
    """

    private static let statuses: [String: (String, minutes: Double)] = [
        "lighthouse": ("state: waiting-PO\ndoing: Release 2.4: gate passed\nbranch: release/2.4", 3),
        "field-notes": ("state: blocked\ndoing: Two snapshot tests fail on the gate\nbranch: fix/snapshots", 18),
        "harbor": ("state: running\ndoing: Port the parser to the stream reader\ndirect: PO on the error paths", 2),
        "tidewater": ("state: idle\ndoing: Done: settings migration\nbranch: main", 60),
        "orchard": ("state: queued\ndoing: Queued: CSV export\nbranch: main", 40),
    ]

    static var sources: HubDashboardSources {
        var reads: [String: HubStatusRead] = [:]
        for (name, (text, minutes)) in statuses {
            reads[name] = .loaded(HubStatusFile.parse(text), modified: now - minutes * 60)
        }
        return HubDashboardSources(
            hub: hub, projects: .success(HubProjectsFile.parse(projects, hub: hub, home: code)),
            ledger: .success(HubLedgerFile.parse(ledger)), statuses: reads, readAt: now - 60
        )
    }

    private static func tab(_ session: String, _ state: TerminalAgentState) -> MenuBarTabFacts {
        MenuBarTabFacts(
            tabID: UUID(), title: "✳ Claude Code", sessionName: session, agent: .claude, agentState: state,
            bellMarked: false, stateSince: nil, seenSince: nil
        )
    }

    private static var live: HubLiveSessions {
        let projects = [
            ("lighthouse", TerminalAgentState.needsAttention, "release/2.4"), ("field-notes", .idle, "fix/snapshots"),
            ("harbor", .working(progress: 60), "feat/stream-parser"), ("tidewater", .idle, "main"),
        ].map { name, state, branch in
            MenuBarProjectFacts(
                url: code.appending(path: name, directoryHint: .isDirectory), name: name, branch: branch,
                agentTabs: [tab(name, state)]
            )
        }
        return HubLiveSessions(projects: projects, moment: MenuBarMoment(instant: .now, date: now))
    }

    /// A dashboard showing the fixture with `harbor` selected.
    static func dashboard() -> HubDashboardViewModel {
        let store = FakeSettingsStore()
        store.set(hub.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
        let sources = sources
        let live = live
        let dashboard = HubDashboardViewModel(.init(
            store: store, reader: FakeHubDashboardReader(sources: sources), watcher: FakeFileWatcher(),
            live: { live }, now: { now }, boardAppeared: {}, boardDisappeared: {}, actions: .none,
            logger: Logger(subsystem: "kite.tests", category: "HubDashboardRender")
        ))
        dashboard.sources = sources
        dashboard.selectedRowID = "harbor"
        return dashboard
    }
}
