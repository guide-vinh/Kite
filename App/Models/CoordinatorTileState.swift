import CoreKit
import Foundation

/// What the rail's coordinator tile shows of the coordinator's tab (HUBINTRO), with the marks the terminal pills use
/// (`TerminalPillAgentMarks`): nothing while Claude Code does not run in a coordinator tab; the agent's colour while it
/// runs; the "working" ring while it works; the attention mark while it needs the user (a bell mark included). Pure.
enum CoordinatorTileState: Sendable, Equatable {
    /// No coordinator tab, or Claude Code is not (or no longer) in its foreground.
    case none
    case running
    /// `progress`: the last OSC 9;4 percentage, `nil` when unknown.
    case working(progress: Int?)
    case needsYou

    /// The state of a coordinator tab: whether its agent runs (the rail's probe), its agent state and whether its bell
    /// mark is set.
    static func resolve(
        isAgentRunning: Bool,
        agentState: TerminalAgentState,
        bellMarked: Bool
    ) -> CoordinatorTileState {
        guard isAgentRunning else {
            return .none
        }
        if TerminalPillAgentMarks.showsAttentionMark(bellMarked: bellMarked, state: agentState) {
            return .needsYou
        }
        if case let .working(progress) = agentState {
            return .working(progress: progress)
        }
        return .running
    }

    /// Whether the coordinator runs.
    var isRunning: Bool {
        self != .none
    }

    /// The ring's progress while working (`TerminalPillWorkingRing`); `nil` otherwise.
    var working: TerminalPillAgentMarks.Working? {
        guard case let .working(progress) = self else {
            return nil
        }
        return TerminalPillAgentMarks.Working(progress: progress)
    }

    /// What VoiceOver adds to the tile's label: the pill's words ("Claude running", "…, Working", "Needs you");
    /// `nil` while none runs.
    func accessibilityValue(bundle: Bundle = .main, locale: Locale = .current) -> String? {
        switch self {
        case .none:
            nil
        case .needsYou:
            TerminalPillAgentMarks.attentionLabel(
                bellMarked: true, state: .needsAttention, bundle: bundle, locale: locale
            )
        case .running, .working:
            TerminalPillAgentMarks.markLabel(
                mark: .agent(.claude), working: working, bundle: bundle, locale: locale
            )
        }
    }
}
