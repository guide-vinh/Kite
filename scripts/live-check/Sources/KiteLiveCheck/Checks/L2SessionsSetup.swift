import Foundation
import LiveCheckCore

/// The sessions L2.ai.rows and L2.ai.keys start (each check on its own, from no project open): in-sync (Kite engine)
/// with tab 1 the claude stub alpha (busy), tab 2 the codex stub gamma (quiet after its banner) and tab 3 a plain
/// shell; ahead with tab 1 the claude stub beta, which rings its bell (the wait cue) while in-sync is shown, so its
/// tab is not seen: Kite's "needs you". In-sync is left shown with tab 1 selected.
@MainActor
struct L2SessionsSetup {
    let t43: T43Driver
    let stubs: L2StubDriver

    static let inSync = FixtureContents.inSyncRepo
    static let ahead = FixtureContents.aheadRepo
    static let sessions = [
        L2MenuBarPlan.Session(name: "alpha", project: inSync, tab: 0, kind: .claude, needsUser: false),
        L2MenuBarPlan.Session(name: "gamma", project: inSync, tab: 1, kind: .codex, needsUser: false),
        L2MenuBarPlan.Session(name: "beta", project: ahead, tab: 0, kind: .claude, needsUser: true),
    ]
    /// The rail's order (in-sync opened first).
    static let rail = [inSync, ahead]
    /// The expected state per session name once set up.
    static let states = [
        "alpha": L2MenuBarLabels.working,
        "gamma": L2MenuBarLabels.idle,
        "beta": L2MenuBarLabels.needsYou,
    ]

    init(context: CheckContext) {
        t43 = T43Driver(context: context)
        stubs = L2StubDriver(context: context, terminal: t43.terminal)
    }

    var stubList: [(AgentStubKind, String)] {
        Self.sessions.map { ($0.kind, $0.name) }
    }

    func setUp() async throws {
        let terminal = t43.terminal
        try await terminal.openKite([Self.inSync])
        try await stubs.start(.claude, name: "alpha")
        try await terminal.newTab()
        try await stubs.start(.codex, name: "gamma")
        try await terminal.newTab()
        try await terminal.open(Self.ahead)
        guard try await t43.workspace.waitForTerminal() else { throw V1CheckError.notFound("ahead's Kite terminal") }
        try await stubs.start(.claude, name: "beta")
        try await terminal.select(Self.inSync)
        try await t43.select(0)
        try stubs.cue(.busy, "alpha")
        try stubs.cue(.wait, "beta")
        t43.context.log("sessions set up; waiting \(Timing.menuBarOutputQuiet) so gamma's banner is no longer recent")
        try await Waiter.pause(Timing.menuBarOutputQuiet)
    }

    func tearDown() async {
        await stubs.quitAll(stubList)
        await t43.finishClean()
    }

    /// Where a row should land: the project and tab index of `name`.
    static func target(of name: String) -> (project: String, tab: Int)? {
        sessions.first { $0.name == name }.map { ($0.project, $0.tab) }
    }
}
