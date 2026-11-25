import SwiftUI

/// A tile's status badges over its avatar (project rail spec §1), told apart by position, size and glyph: an agent
/// running top-right (14 pt disc: `ClaudeBadge` with a white sparkle for Claude Code, `SecondaryLabel` with the code
/// glyph cut out for Codex, POL2), terminal running bottom-right (9 pt
/// `RunningIndicator` dot), uncommitted changes bottom-left (8 pt `RailDirty` dot), a terminal bell not looked at yet
/// top-left (8 pt accent dot, the colour of the tab's bell mark; brief 42c). Only the discs: their 2 pt rings
/// are holes in the avatar (`ProjectRailAvatarView.cutouts`). Not accessibility elements: the tile's value says the
/// same.
struct ProjectRailBadgesView: View {
    let item: ProjectRailItem
    var role = ProjectRailEntry.Role.project
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        let side = scale.length(Layout.projectRailAvatarSize)
        ZStack(alignment: .topLeading) {
            ForEach(ProjectRailBadge.badges(for: item, role: role), id: \.self) { badge in
                disc(badge)
                    .position(badge.centre(inAvatarOf: side, scale: scale))
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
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
                .uiFont(Typography.railClaudeGlyph)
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
