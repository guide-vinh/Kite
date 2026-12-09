import CoreGraphics
import Foundation
import LiveCheckCore

/// L2.ai.codexPill (LC2 Peer 4): a Codex tab's pill shows the Codex mark, not Claude Code's sparkle. In in-sync, tab 1
/// runs the claude stub and tab 2 the codex stub (both started by their paths, `L2StubDriver`); tab 3, a plain shell,
/// is selected, so both agent pills sit on the same unselected plate. Once tab 1 says "Claude running" and tab 2
/// "Codex running" (AX), the window is captured and each pill's mark box (`L2PillMarkGeometry`) is cut from the crop;
/// `L2CodexPillVerdict` compares the two glyphs. AX gives the mark's label only (`TerminalTabButton.mark`:
/// `.accessibilityElement(children: .ignore)` + label, inside a pill that combines its children), never its symbol,
/// so the glyph itself is judged on the pixels. Evidence: the window crop, both mark crops, and a readout of what was
/// found against what is expected.
struct L2CodexPillCheck: Check {
    let id = "L2.ai.codexPill"

    static let claudeName = "pillclaude"
    static let codexName = "pillcodex"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let t43 = T43Driver(context: context)
        let stubs = L2StubDriver(context: context, terminal: t43.terminal)
        return try await t43.terminal.session(cleanup: {
            await stubs.quitAll([(.claude, Self.claudeName), (.codex, Self.codexName)])
            await t43.finishClean()
        }, { verdict in
            try await t43.terminal.openKite([FixtureContents.inSyncRepo])
            try await stubs.start(.claude, name: Self.claudeName)
            try await t43.terminal.newTab()
            try await stubs.start(.codex, name: Self.codexName)
            try await t43.terminal.newTab()
            let marked = try await Waiter.until(timeout: Timing.menuBarSessionsWait) {
                try Self.says(L2PillMarkLabels.claude, t43.pill(0)) && Self.says(L2PillMarkLabels.codex, t43.pill(1))
            }
            context.log(marked ? "both agent pills are marked" : "the agent pills' marks did not both show (judged)")
            try await Waiter.pause(Timing.stripSettle)
            try await judge(t43, &verdict)
        })
    }

    @MainActor
    private static func says(_ label: String, _ pill: AXElement) -> Bool {
        TerminalAX.ownTexts(pill).contains { $0?.contains(label) == true }
    }

    @MainActor
    private func judge(_ t43: T43Driver, _ verdict: inout TerminalVerdict) async throws {
        let context = t43.context
        let claudePill = try t43.pill(0)
        let codexPill = try t43.pill(1)
        let shot = await context.screenshot()
        let window = WindowLocator.window(pid: context.pid)?.bounds
        let image = Self.decode(shot.url, context)
        let claude = L2PillMarkCrop.cut(claudePill, "claude", image: image, window: window, context)
        let codex = L2PillMarkCrop.cut(codexPill, "codex", image: image, window: window, context)
        let result = L2CodexPillVerdict.decide(
            claudeTexts: TerminalAX.ownTexts(claudePill).compactMap(\.self),
            codexTexts: TerminalAX.ownTexts(codexPill).compactMap(\.self),
            claude: claude.glyph, codex: codex.glyph
        )
        verdict.require(
            result.passed, "tab 2's pill (codex stub) shows the Codex mark, not Claude Code's sparkle",
            seen: result.summary
        )
        let lines = [
            "window crop: " + (shot.url?.lastPathComponent ?? shot.note ?? "missing")
                + (shot.note.map { " (\($0))" } ?? ""),
            "window bounds: " + (window.map(TerminalGeometry.describe) ?? "not found"),
            "selected pill: " + Self.selected(t43),
        ] + claude.lines + codex.lines + Self.verdictLines(result)
        verdict.note("readout \(L2Evidence(context: context).readout(lines))")
    }

    /// The selected pill's number (tab 3 expected), for the readout.
    @MainActor
    private static func selected(_ t43: T43Driver) -> String {
        do {
            return try t43.selectedIndex().map { "\($0 + 1) (expected 3)" } ?? "none (expected 3)"
        } catch {
            return "unread: \(error.localizedDescription)"
        }
    }

    /// Reads the window crop's pixels; `nil` (said in the log) when there is none or it cannot be read.
    @MainActor
    private static func decode(_ url: URL?, _ context: CheckContext) -> RGBAImage? {
        guard let url else { return nil }
        do {
            return try PNGCodec.read(url)
        } catch {
            context.log("window crop unreadable: \(error.localizedDescription)")
            return nil
        }
    }

    private static func verdictLines(_ result: L2CodexPillVerdict) -> [String] {
        [
            "verdict: " + result.summary,
            "expected label \"\(L2PillMarkLabels.codex)\" (Terminal.xcstrings terminal.tab.codex) and a glyph that is "
                + "not \(L2PillMarkLabels.claudeSymbol)",
            "source: App/Views/Terminal/TabStrip/TerminalTabButton.swift:142 "
                + "TerminalPillMark.resolve(…, isClaude: agent != nil) ("
                + "App/Models/Terminal/TabStrip/TerminalPillMark.swift:21, any agent → .claude); :168-169 "
                + "case .claude: Image(systemName: SymbolName.claudeSparkle); label only: "
                + "App/Models/Terminal/TabStrip/TerminalPillAgentMarks.swift:37",
            "AX: the mark's symbol is not exposed (label only, pill combines children). Smallest exposure: an "
                + "accessibilityIdentifier on the pill naming its mark, e.g. terminalPill.mark.<symbol name>",
        ]
    }
}
