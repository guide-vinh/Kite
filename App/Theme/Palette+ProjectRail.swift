import SwiftUI

/// The project rail's colours (brief 28): its badges and avatar fills (its plates are the glass plates).
extension Palette {
    /// The uncommitted-changes dot.
    var railDirty: Color {
        asset(.railDirty)
    }

    /// The Claude-running disc.
    var claudeBadge: Color {
        asset(.claudeBadge)
    }

    /// An agent's mark (`TerminalAgentKind.markSymbol`) in the terminal pill and the menu bar row: Claude Code's
    /// sparkle in `ClaudeBadge`, Codex's glyph in the secondary label colour (POL1, POL2).
    func agentMark(_ agent: TerminalAgentKind) -> Color {
        agent == .claude ? claudeBadge : secondaryLabel
    }

    /// The glyph in a rail tile's agent disc (filled `agentMark`): white on Claude Code's `ClaudeBadge` disc; the shell
    /// colour on Codex's grey disc, so the code glyph reads as cut out of it in light and dark (POL2).
    func agentBadgeGlyph(_ agent: TerminalAgentKind) -> Color {
        agent == .claude ? onSelection : shellBackground
    }

    /// A project's avatar fill.
    func avatar(_ color: ProjectAvatarColor) -> Color {
        asset(color.assetName)
    }
}
