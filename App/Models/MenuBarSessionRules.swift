import CoreKit
import Foundation

/// Which state a menu bar row shows and since when (step 52, FR-TERM-84). Pure. The first source that applies decides
/// the state:
/// 1. the AI tool's own status (`AgentSessionFacts.status`): waiting → Needs you (with its reason), working →
///    Working, idle → Idle, failed → Error. Kite seeing the tab does not end it: only the tool's file does;
/// 2. the bell mark or Kite's "needs you" (`TerminalPillAgentMarks.showsAttentionMark`) → Needs you;
/// 3. OSC 9;4 working → Working (with its percentage);
/// 4. the title's glyph: busy → Working, idle → Idle (an explicit idle glyph is not overruled by output, such as the
///    echo of the user typing into the agent's prompt);
/// 5. output within `Timing.menuBarOutputRecency` → Working;
/// 6. otherwise Idle.
///
/// The time is the first one known: the tool's `statusSince`; the tab's last state change (unless it predates the
/// agent); the tool's last activity, else the tab's last output; when the agent was first seen (or its process
/// started). Each row's time is its own. The context keeps its window only while the tokens in use fit it.
enum MenuBarSessionRules {
    static func state(
        of tab: MenuBarTabFacts, glyph: AgentTitle.Glyph?, now: ContinuousClock.Instant
    ) -> MenuBarSessionState {
        if let status = tab.facts?.status {
            return state(of: status, agentState: tab.agentState)
        }
        if TerminalPillAgentMarks.showsAttentionMark(bellMarked: tab.bellMarked, state: tab.agentState) {
            return .needsYou(reason: nil)
        }
        if case let .working(progress) = tab.agentState {
            return .working(progress: progress)
        }
        switch glyph {
        case .busy: return .working(progress: nil)
        case .idle: return .idle
        case nil: break
        }
        if let output = tab.lastOutputAt, output.duration(to: now) < Timing.menuBarOutputRecency {
            return .working(progress: nil)
        }
        return .idle
    }

    static func since(of tab: MenuBarTabFacts, moment: MenuBarMoment) -> ContinuousClock.Instant? {
        if let statusSince = tab.facts?.statusSince {
            return moment.instant(of: statusSince)
        }
        if let changed = tab.stateSince, tab.seenSince.map({ changed >= $0 }) ?? true {
            return changed
        }
        if let activity = tab.facts?.lastActivity {
            return moment.instant(of: activity)
        }
        return tab.lastOutputAt ?? tab.seenSince
    }

    /// The context a row shows: the tool's, except that a window smaller than the tokens in use is not trusted (a
    /// catalog that does not know a larger-window variant of the model): the row then shows the tokens alone, never a
    /// percentage over 100% or a full bar.
    static func context(_ usage: AgentContextUsage?) -> AgentContextUsage? {
        guard let usage, let window = usage.windowTokens, usage.usedTokens > window else {
            return usage
        }
        return AgentContextUsage(usedTokens: usage.usedTokens, windowTokens: nil)
    }

    /// A row's sparkline points (G6): the samples' shares of the window, then the current share when it differs from
    /// the last sample. Empty, so nothing is drawn, when the current window is unknown (no fake zero) or there are
    /// fewer than `Limits.agentContextSparklineMinPoints` points.
    static func contextHistory(_ samples: [AgentContextSample], current: AgentContextUsage?) -> [Double] {
        guard let fraction = current?.fraction else {
            return []
        }
        var points = samples.map(\.fraction)
        if samples.last?.usage != current {
            points.append(fraction)
        }
        return points.count >= Limits.agentContextSparklineMinPoints ? points : []
    }

    /// Whether a row warns that its session is near the window (G6): only with a known, trusted window.
    static func isNearWindow(_ context: AgentContextUsage?) -> Bool {
        guard let fraction = context?.fraction else {
            return false
        }
        return fraction >= Limits.agentContextNearWindowFraction
    }

    private static func state(of status: AgentSessionStatus, agentState: TerminalAgentState) -> MenuBarSessionState {
        switch status {
        case let .waiting(reason):
            return .needsYou(reason: reason)
        case .working:
            if case let .working(progress) = agentState {
                return .working(progress: progress)
            }
            return .working(progress: nil)
        case .idle:
            return .idle
        case .failed:
            return .error
        }
    }
}
