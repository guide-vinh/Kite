import Foundation
import LiveCheckCore

/// L2.ai.stub (brief LC2-p1 items 1 and 6): in a Kite-engine tab of in-sync, the export line puts the stubs first on
/// PATH and `command -v` shows claude and codex resolving to them. The claude stub (started by its path) shows its
/// banner, runs under the copy, and the rail tile says "Claude running" (the copy's agent rule sees it); the busy cue
/// puts its title on the pill; the wait cue prints the permission question; the quit cue ends it and the shell answers.
/// The codex stub shows its banner, the tile says "Codex running", ⌃C twice ends it. While each runs, the copy's whole
/// process tree holds no internet socket (`NetworkProbe`).
struct L2StubCheck: Check {
    let id = "L2.ai.stub"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let t43 = T43Driver(context: context)
        let stubs = L2StubDriver(context: context, terminal: t43.terminal)
        var lines: [String] = []
        return try await t43.terminal.session(cleanup: {
            await stubs.quitAll([(.claude, "stubcheck"), (.codex, "stubcodex")])
            await t43.finishClean()
        }, { verdict in
            try await t43.terminal.openKite([FixtureContents.inSyncRepo])
            try await resolves(t43, stubs, &verdict, &lines)
            try await claudePart(t43, stubs, &verdict, &lines)
            try await codexPart(t43, stubs, &verdict, &lines)
            lines.append("terminal text at the end:\n" + t43.workspace.terminalText)
            verdict.note("readout \(L2Evidence(context: context).readout(lines))")
        })
    }

    @MainActor
    private func resolves(
        _ t43: T43Driver, _ stubs: L2StubDriver, _ verdict: inout TerminalVerdict, _ lines: inout [String]
    ) async throws {
        try await t43.workspace.run(AgentStubCommand.exportPath(stubs.layout))
        try await t43.workspace.run(AgentStubCommand.whichLine)
        var paths: [String] = []
        _ = try await t43.workspace.waitForText { text in
            paths = AgentStubCommand.resolvedPaths(in: text)
            return paths.count >= AgentStubKind.allCases.count
        }
        let wanted = AgentStubKind.allCases.map { stubs.layout.script($0).path }
        verdict.require(
            paths == wanted,
            "claude and codex resolve to the stubs on the tab's PATH",
            seen: paths.isEmpty ? "nothing printed" : paths.joined(separator: ", ")
        )
        lines.append("command -v: " + paths.joined(separator: ", "))
    }

    @MainActor
    private func claudePart(
        _ t43: T43Driver, _ stubs: L2StubDriver, _ verdict: inout TerminalVerdict, _ lines: inout [String]
    ) async throws {
        try await stubs.start(.claude, name: "stubcheck")
        try await started(.claude, t43, &verdict, &lines)
        try stubs.cue(.busy, "stubcheck")
        let busy = AgentStubKind.claude.title(name: "stubcheck", busy: true)
        let titled = try await Waiter.until(timeout: Timing.stubCueWait) {
            try TerminalAX.ownTexts(t43.pill(0)).contains { $0?.contains(busy) == true }
        }
        try verdict.require(
            titled,
            "busy cue: the pill carries the title \"\(busy)\"",
            seen: TerminalAX.ownTexts(t43.pill(0)).compactMap(\.self).joined(separator: " | ")
        )
        try stubs.cue(.wait, "stubcheck")
        let asked = try await t43.workspace.waitForText(timeout: Timing.stubCueWait) {
            $0.contains(AgentStubScript.waitLine)
        }
        verdict.require(asked, "wait cue: the permission question shows", seen: asked ? "shown" : "not in the text")
        try stubs.cue(.quit, "stubcheck")
        let ended = try await stubs.waitFor(.claude, name: "stubcheck", running: false)
        let answers = ended ? try await t43.workspace.shellAnswers(tag: "L2-stub-claude") : false
        verdict.require(
            ended && answers,
            "quit cue: the stub ends and the shell answers",
            seen: "\(ended ? "ended" : "still runs"), marker \(answers ? "shown" : "missing")"
        )
    }

    @MainActor
    private func codexPart(
        _ t43: T43Driver, _ stubs: L2StubDriver, _ verdict: inout TerminalVerdict, _ lines: inout [String]
    ) async throws {
        try await stubs.start(.codex, name: "stubcodex")
        try await started(.codex, t43, &verdict, &lines)
        try await t43.workspace.interrupt()
        try await Waiter.pause(Timing.claudeInterruptGap)
        try await t43.workspace.interrupt()
        let ended = try await stubs.waitFor(.codex, name: "stubcodex", running: false)
        let answers = ended ? try await t43.workspace.shellAnswers(tag: "L2-stub-codex") : false
        verdict.require(
            ended && answers,
            "Ctrl-C twice: the codex stub ends and the shell answers",
            seen: "\(ended ? "ended" : "still runs"), marker \(answers ? "shown" : "missing")"
        )
    }

    /// The banner shows, the in-sync tile names the agent, and the tree holds no internet socket.
    @MainActor
    private func started(
        _ kind: AgentStubKind, _ t43: T43Driver, _ verdict: inout TerminalVerdict, _ lines: inout [String]
    ) async throws {
        let banner = try await t43.workspace.waitForText(timeout: Timing.stubStartWait) {
            $0.contains(kind.bannerMarker)
        }
        verdict.require(banner, "\(kind.program) stub: its banner shows", seen: banner ? "shown" : "not in the text")
        let name = FixtureContents.inSyncRepo
        var tile = ""
        let seen = try await Waiter.until(timeout: Timing.menuBarSessionsWait) {
            tile = try t43.workspace.tile(name, in: t43.terminal.window())?.valueText ?? ""
            return tile.components(separatedBy: ", ").contains(kind.railRunningPart)
        }
        verdict.require(seen, "the \(name) tile says \"\(kind.railRunningPart)\"", seen: tile)
        let network = await NetworkProbe(tools: t43.context.tools).sample(pid: t43.context.pid)
        verdict.require(
            !network.hasSockets && !network.isUnreadable,
            "no internet socket in the copy's tree while the \(kind.program) stub runs",
            seen: network.summary
        )
        let shot = await t43.context.screenshot()
        lines.append("\(kind.program): tile \"\(tile)\", \(network.summary), screenshot "
            + (shot.url?.lastPathComponent ?? shot.note ?? "missing"))
    }
}
