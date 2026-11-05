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

    /// A project's avatar fill.
    func avatar(_ color: ProjectAvatarColor) -> Color {
        asset(color.assetName)
    }
}
