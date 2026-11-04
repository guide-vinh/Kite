import SwiftUI

/// The project rail's colours (brief 28): its surfaces, badges and avatar fills.
extension Palette {
    /// The rail column's fill.
    var railBackground: Color {
        asset(.railBackground)
    }

    /// A hovered tile's plate.
    var railHover: Color {
        asset(.railHover)
    }

    /// The current project's plate.
    var railActive: Color {
        asset(.railActive)
    }

    /// The uncommitted-changes dot.
    var railDirty: Color {
        asset(.railDirty)
    }

    /// The Claude-running disc.
    var claudeBadge: Color {
        asset(.claudeBadge)
    }

    /// A project's avatar fill.
    func avatar(_ color: ProjectAvatarColor) -> Color {
        asset(color.assetName)
    }
}
