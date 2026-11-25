import CoreKit
import Foundation
@testable import Kite

/// The sessions board's fixture (G3-B): 3 projects, 7 agent tabs, on fixed clocks so each row's time
/// reads the same in every render. Claude Code and Codex; Working (Running Bash), Needs you (permission), Needs you
/// with no reason (only Kite saw it), Error, Idle; context with a known window, with an unknown window, and none; a
/// long branch; a project that is not a repository (its Review is unavailable). The rows' open and review targets are
/// recorded. Neutral, invented names. G6: the rows with a known window have a context series (a sparkline), one with a
/// drop (a /compact); two are past the near-the-window threshold (88%, 97%).
@MainActor
struct SessionsBoardFixture {
    /// The targets the board's routing received.
    final class Routed {
        var opened: [TerminalNotificationTarget] = []
        var reviewed: [TerminalNotificationTarget] = []
    }

    let board: SessionsBoardViewModel
    let source: FakeMenuBarSessionSource
    let routed: Routed

    var opened: [TerminalNotificationTarget] {
        routed.opened
    }

    var reviewed: [TerminalNotificationTarget] {
        routed.reviewed
    }

    static let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)
    static let lighthouse = URL(filePath: "/Developer/lighthouse", directoryHint: .isDirectory)
    static let notes = URL(filePath: "/Developer/field-notes", directoryHint: .isDirectory)
    static let wall = Date(timeIntervalSinceReferenceDate: 800_000_000)
    static let longBranch = "feature/typed-settings-keys-and-a-migration-for-old-values"

    init(empty: Bool = false) {
        let now = ContinuousClock.now
        source = FakeMenuBarSessionSource()
        source.menuBarProjects = empty ? [] : Self.projects(now: now)
        let routed = Routed()
        self.routed = routed
        let routing = SessionsBoardRouting(
            open: { routed.opened.append($0) }, review: { routed.reviewed.append($0) },
            reviewUnavailableReason: { $0.project == Self.notes ? .notARepository : nil },
            selectedTab: { nil }
        )
        board = SessionsBoardViewModel(
            source: source, routing: routing, clock: { now }, wallClock: { Self.wall }, startDetection: {}
        )
    }

    private static func projects(now: ContinuousClock.Instant) -> [MenuBarProjectFacts] {
        let ago = { (seconds: TimeInterval) in wall.addingTimeInterval(-seconds) }
        let tab = { (
            title: String,
            agent: TerminalAgentKind,
            state: TerminalAgentState,
            minutes: Int,
            facts: AgentSessionFacts?,
            history: [Int]
        ) in
            MenuBarTabFacts(
                tabID: UUID(), title: title, agent: agent, agentState: state, bellMarked: false,
                stateSince: now - .seconds(minutes * 60 + 5), seenSince: now - .seconds(3600),
                lastOutputAt: now - .seconds(600), facts: facts,
                contextSamples: samples(history, window: facts?.context?.windowTokens, now: now)
            )
        }
        let harbor = [
            // A known percentage: the ring is drawn still (the turning arc never lets a popup's frames settle).
            tab("✳ Fix the login redirect", .claude, .working(progress: 60), 2, AgentSessionFacts(
                status: .working, statusSince: ago(130), model: "claude-opus-5-5",
                context: AgentContextUsage(usedTokens: 620_000, windowTokens: 1_000_000), currentTool: "Bash"
            ), [80000, 210_000, 340_000, 300_000, 450_000, 560_000]),
            tab("Port the parser", .codex, .needsAttention, 12, nil, []),
            tab("✳ Review the test plan", .claude, .idle, 7, AgentSessionFacts(
                status: .waiting(.permission), statusSince: ago(420), model: "claude-sonnet-4-5",
                context: AgentContextUsage(usedTokens: 86400, windowTokens: nil)
            ), [40000, 60000]),
        ]
        let lighthouse = [
            tab("✳ Write the release notes", .claude, .idle, 65, AgentSessionFacts(
                status: .failed, statusSince: ago(3900), model: "claude-haiku-4-5-20251001",
                context: AgentContextUsage(usedTokens: 176_000, windowTokens: 200_000)
            ), [60000, 110_000, 150_000]),
            tab("Tidy the parser tests", .codex, .idle, 25, AgentSessionFacts(status: .idle, model: "gpt-5-codex"), []),
            tab("Rename the settings keys", .claude, .working(progress: 40), 1, nil, []),
        ]
        let notes = [
            tab("✳ Draft the onboarding guide", .claude, .idle, 9, AgentSessionFacts(
                status: .idle, statusSince: ago(540), model: "claude-opus-5-5",
                context: AgentContextUsage(usedTokens: 968_000, windowTokens: 1_000_000)
            ), [120_000, 380_000, 610_000, 240_000, 520_000, 790_000, 900_000]),
        ]
        return [
            MenuBarProjectFacts(url: Self.harbor, name: "harbor", branch: "main", agentTabs: harbor),
            MenuBarProjectFacts(url: Self.lighthouse, name: "lighthouse", branch: longBranch, agentTabs: lighthouse),
            MenuBarProjectFacts(url: Self.notes, name: "field-notes", branch: nil, agentTabs: notes),
        ]
    }

    /// G6: a context series, one sample every `Timing.agentContextSampleInterval` up to `now`; none without a window
    /// (as the sampler takes none).
    private static func samples(_ used: [Int], window: Int?, now: ContinuousClock.Instant) -> [AgentContextSample] {
        guard let window else {
            return []
        }
        return used.enumerated().map { index, tokens in
            AgentContextSample(
                at: now - Timing.agentContextSampleInterval * (used.count - index),
                usage: AgentContextUsage(usedTokens: tokens, windowTokens: window)
            )
        }
    }
}
