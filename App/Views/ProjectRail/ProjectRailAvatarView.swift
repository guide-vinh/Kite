import SwiftUI

/// A project's avatar: its fixed fill with the white two-letter initials (13 pt semibold; 12 in a small avatar), minus
/// its badges' cut-outs when it carries badges. Decorative for accessibility: the tile or popover around it carries the
/// name.
struct ProjectRailAvatarView: View {
    let initials: String
    let avatar: ProjectAvatarColor
    let size: CGFloat
    /// Holes for the badges' rings (`ProjectRailBadge.cutout(inAvatarOf:)`).
    var cutouts: [CGRect] = []
    /// The corner radius (spec §5: 8 for the rail's 32 pt avatar, 7 for a 26–28 pt one).
    var cornerRadius: CGFloat = Layout.Radius.avatar
    /// The initials' font (spec §6: 13 semibold, 12 in a 26–28 pt avatar).
    var initialsFont: FontToken = Typography.railInitials
    @Environment(\.palette) private var palette

    var body: some View {
        let shape = ProjectRailAvatarShape(cutouts: cutouts, cornerRadius: cornerRadius)
        shape
            .fill(palette.avatar(avatar))
            .frame(width: size, height: size)
            .overlay {
                Text(verbatim: initials)
                    .uiFont(initialsFont)
                    .foregroundStyle(palette.onSelection)
                    .lineLimit(1)
                    .minimumScaleFactor(Layout.projectRailInitialsMinimumScale)
                    // Clipped in the avatar's frame: the cut-outs are in avatar coordinates, and clipping the text's
                    // own smaller frame put the top-left (bell) hole over the initials (brief 42 Peer 4).
                    .frame(width: size, height: size)
                    .clipShape(shape)
            }
            .accessibilityHidden(true)
    }
}
