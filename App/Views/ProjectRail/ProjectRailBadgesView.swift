import SwiftUI

/// A tile's status badges over its avatar (project rail spec §1), told apart by position, size and glyph: an agent
/// running top-right (14 pt disc: `ClaudeBadge` with a white sparkle for Claude Code, `SecondaryLabel` with the code
/// glyph cut out for Codex, POL2), terminal running bottom-right (9 pt
/// `RunningIndicator` dot), uncommitted changes bottom-left (8 pt `RailDirty` dot), a terminal bell not looked at yet
/// top-left (8 pt accent dot, the colour of the tab's bell mark; brief 42c). Each disc has a thin ring in the rail's
/// colour (`ShellBackground`, `Layout.projectRailBadgeSeparatorWidth`) that separates it from the avatar under it, as
/// macOS draws a badge; the avatar itself stays whole (ADR 2026-12-02 rail-badges-without-cut-outs). Not accessibility
/// elements: the tile's value says the same.
struct ProjectRailBadgesView: View {
    let item: ProjectRailItem
    var role = ProjectRailEntry.Role.project
    /// The scale the avatar under the badges is drawn at (the tile's), so each badge sits on that avatar's corner.
    let scale: UIScale
    @Environment(\.palette) private var palette

    var body: some View {
        let side = scale.length(Layout.projectRailAvatarSize)
        ZStack(alignment: .topLeading) {
            ForEach(ProjectRailBadge.badges(for: item, role: role), id: \.self) { badge in
                ringedDisc(badge)
                    .position(badge.centre(inAvatarOf: side, scale: scale))
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }

    /// The disc on its ring: a circle in the rail's colour as wide as the disc plus the ring on each side.
    private func ringedDisc(_ badge: ProjectRailBadge) -> some View {
        let footprint = badge.diameter(at: scale) + 2 * Layout.projectRailBadgeSeparatorWidth
        return Circle()
            .fill(palette.shellBackground)
            .frame(width: footprint, height: footprint)
            .overlay { disc(badge) }
    }

    private func disc(_ badge: ProjectRailBadge) -> some View {
        Circle()
            .fill(fill(badge.kind))
            .frame(width: badge.diameter(at: scale), height: badge.diameter(at: scale))
            .overlay {
                if badge.kind == .claude {
                    agentGlyph
                } else if badge.kind == .worktree {
                    Image(systemName: SymbolName.navigatorChanges)
                        .font(.system(size: scale.length(Layout.projectRailWorktreeGlyphSize), weight: .bold))
                        .foregroundStyle(palette.contentBackground)
                }
            }
    }

    /// The running agent (Claude Code when both run, as the rail's detection decides).
    private var agent: TerminalAgentKind {
        item.agent ?? .claude
    }

    /// The agent's own glyph in its disc (POL2): Claude Code's sparkle at its point size; Codex's wide code glyph
    /// fitted into the disc's glyph box. Decorative: the disc carries the contrast.
    @ViewBuilder private var agentGlyph: some View {
        switch agent {
        case .claude:
            Image(systemName: agent.markSymbol)
                .font(scale.font(Typography.railClaudeGlyph)) // The tile's scale, as the disc (RAILINITIALS).
                .foregroundStyle(palette.agentBadgeGlyph(agent))
        case .codex:
            Image(systemName: agent.markSymbol)
                .resizable()
                .scaledToFit()
                .fontWeight(.bold)
                .foregroundStyle(palette.agentBadgeGlyph(agent))
                .frame(width: scale.length(Layout.projectRailAgentGlyphBox))
        }
    }

    private func fill(_ kind: ProjectRailBadge.Kind) -> Color {
        switch kind {
        case .claude:
            palette.agentMark(agent)
        case .terminal:
            palette.runningIndicator
        case .dirty:
            palette.railDirty
        case .bell:
            palette.accentText
        case .worktree:
            palette.label
        }
    }
}
