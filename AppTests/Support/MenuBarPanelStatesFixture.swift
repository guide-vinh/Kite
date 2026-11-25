import CoreKit
import Foundation
@testable import Kite

/// The menu bar panel's "states" render (step 52): every state with a context (known window, unknown window, none),
/// a long name, a long branch, and a project whose only session carries its name (no header). Neutral names. The
/// windows are the ones Claude Code's model catalog gives (Opus 5.5 1M, Haiku 4.5 200k; Sonnet 4.5 unknown), and the
/// bars show each level: 62% (accent), 88% (warning), 97% (critical). G6: each row with a known window has a context
/// series rising to its value (a sparkline), and the 88% and 97% rows warn near the window.
enum MenuBarPanelStatesFixture {
    private static let lighthouse = URL(filePath: "/Developer/lighthouse", directoryHint: .isDirectory)
    private static let orchard = URL(filePath: "/Developer/orchard", directoryHint: .isDirectory)

    static func projects(now: ContinuousClock.Instant, wall: Date, branch: String) -> [MenuBarProjectFacts] {
        let tab = { (title: String, agent: TerminalAgentKind, state: TerminalAgentState, facts: AgentSessionFacts?) in
            MenuBarTabFacts(
                tabID: UUID(), title: title, agent: agent, agentState: state, bellMarked: false,
                stateSince: nil, seenSince: now - .seconds(3600), lastOutputAt: now - .seconds(600), facts: facts,
                contextSamples: history(of: facts?.context, now: now)
            )
        }
        let ago = { (seconds: TimeInterval) in wall.addingTimeInterval(-seconds) }
        let lighthouseTabs = [
            tab("◐ Fix the login redirect", .claude, .idle, AgentSessionFacts(
                status: .working, statusSince: ago(40), model: "claude-opus-5-5",
                context: AgentContextUsage(usedTokens: 620_000, windowTokens: 1_000_000), currentTool: "Bash"
            )),
            tab("✳ Review the test plan", .claude, .idle, AgentSessionFacts(
                status: .waiting(.permission), statusSince: ago(420), model: "claude-sonnet-4-5",
                context: AgentContextUsage(usedTokens: 86400, windowTokens: nil)
            )),
            tab("Tidy the parser tests", .codex, .idle, AgentSessionFacts(status: .idle, model: "gpt-5-codex")),
            tab("✳ Write the release notes", .claude, .idle, AgentSessionFacts(
                status: .failed, statusSince: ago(3900), model: "claude-haiku-4-5-20251001",
                context: AgentContextUsage(usedTokens: 176_000, windowTokens: 200_000)
            )),
            tab(
                "Refactor the whole settings persistence layer to typed keys and migrate every old value",
                .claude, .working(progress: 60), nil
            ),
        ]
        return [
            MenuBarProjectFacts(url: lighthouse, name: "lighthouse", branch: branch, agentTabs: lighthouseTabs),
            MenuBarProjectFacts(url: orchard, name: "orchard", branch: "main", agentTabs: [
                tab("✳ orchard", .claude, .idle, AgentSessionFacts(
                    status: .idle, statusSince: ago(90), model: "claude-opus-5-5",
                    context: AgentContextUsage(usedTokens: 968_000, windowTokens: 1_000_000)
                )),
            ]),
        ]
    }

    /// G6: four samples, 30 s apart, rising to a quarter below `usage`; none without a window.
    private static func history(of usage: AgentContextUsage?, now: ContinuousClock.Instant) -> [AgentContextSample] {
        guard let usage, let window = usage.windowTokens else {
            return []
        }
        let shares = [0.2, 0.45, 0.4, 0.75]
        return shares.enumerated().map { index, share in
            AgentContextSample(
                at: now - Timing.agentContextSampleInterval * (shares.count - index),
                usage: AgentContextUsage(usedTokens: Int(Double(usage.usedTokens) * share), windowTokens: window)
            )
        }
    }
}
