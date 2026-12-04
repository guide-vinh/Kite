import Foundation

/// The attention mark a terminal pill or a rail tile shows (step 50 A3, 68330c30). A bell, an agent's request or a
/// long command in a tab the user does not see makes the tab need the user: the pill says "Needs you"
/// (`terminal.tab.needsYou`) and its project's tile "a terminal needs you" (`projectRail.accessibility.needsYou`).
/// A bell mark alone, with no tab needing the user, keeps the older "Bell rang" / "terminal bell rang".
public enum AttentionMark: Sendable, Equatable {
    case needsYou
    case bell

    /// The mark in a pill's own texts (label, value, help), `nil` when it shows none. "Needs you" wins, as in the app
    /// (`TerminalPillAgentMarks.attentionLabel`).
    public static func pill(_ texts: [String?]) -> AttentionMark? {
        let present = texts.compactMap(\.self)
        if present.contains(where: { $0.contains(TerminalLabels.pillNeedsYou) }) {
            return .needsYou
        }
        return present.contains { $0.contains(TerminalLabels.pillBell) } ? .bell : nil
    }

    /// The mark a bell leaves on the pill of the tab in view (seen: selected, window on screen, Kite active). The app
    /// flashes that tab and marks nothing; with the system's Reduce Motion on it shows the "Bell rang" mark instead of
    /// the flash (`TerminalBellState.ring`). A tab in view never needs the user.
    public static func inViewBell(reduceMotion: Bool) -> AttentionMark? {
        reduceMotion ? .bell : nil
    }

    /// The mark among a tile value's parts (`ProjectRailAccessibility.value`), `nil` when it shows none.
    public static func tile(parts: [String]) -> AttentionMark? {
        if parts.contains(V1Labels.needsYou) {
            return .needsYou
        }
        return parts.contains(V1Labels.bellRang) ? .bell : nil
    }
}
