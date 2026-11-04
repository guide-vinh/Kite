import SwiftUI

/// A project's avatar: its fixed fill with the white two-letter initials (13 pt semibold). Decorative for
/// accessibility: the tile or popover around it carries the name.
struct ProjectRailAvatarView: View {
    let initials: String
    let avatar: ProjectAvatarColor
    let size: CGFloat
    @Environment(\.palette) private var palette

    var body: some View {
        RoundedRectangle(cornerRadius: Layout.projectRailAvatarRadius, style: .continuous)
            .fill(palette.avatar(avatar))
            .frame(width: size, height: size)
            .overlay {
                Text(verbatim: initials)
                    .font(Typography.railInitials)
                    .foregroundStyle(palette.onSelection)
                    .lineLimit(1)
                    .minimumScaleFactor(Layout.projectRailInitialsMinimumScale)
            }
            .accessibilityHidden(true)
    }
}
