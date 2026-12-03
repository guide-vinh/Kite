import SwiftUI

/// A project's avatar: its fixed fill with the white two-letter initials (13 pt semibold; 12 in a small avatar), or the
/// project's own app icon when its folder has one and Settings > General shows them (`ProjectIconStore`, read from the
/// environment for `projectURL`). Always the whole rounded square: badges sit over its corners with their own ring
/// (`ProjectRailBadgesView`, ADR 2026-12-02 rail-badges-without-cut-outs), never cut into it. The icon fills the same
/// rounded square, clipped to it (an icon with transparency sits inset on a neutral plate and shows the plate, never
/// the glass), so the avatar keeps its size and shape and nothing moves when the icon arrives after the initials. Decorative for accessibility: the
/// tile or popover around it carries the name.
struct ProjectRailAvatarView: View {
    let initials: String
    let avatar: ProjectAvatarColor
    let size: CGFloat
    /// The project whose icon replaces the initials; `nil`: always the initials.
    var projectURL: URL?
    /// The corner radius (spec §5: 8 for the rail's 32 pt avatar, 7 for a 26–28 pt one).
    var cornerRadius: CGFloat = Layout.Radius.avatar
    /// The initials' font (spec §6: 13 semibold, 12 in a 26–28 pt avatar).
    var initialsFont: FontToken = Typography.railInitials
    /// The scale the initials are drawn at: the rail tile passes its own (RAILINITIALS), so they grow with the avatar
    /// it sizes; `nil`: the environment's text size.
    var scale: UIScale?
    @Environment(\.uiScale) private var environmentScale
    @Environment(\.palette) private var palette
    @Environment(\.projectIcons) private var icons

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        Group {
            if let projectURL, let icons, let icon = icons.icon(for: projectURL) {
                iconFace(icon, fit: icons.fit(for: projectURL), in: shape)
            } else {
                initialsFace(in: shape)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .task(id: iconRequest) {
            if let iconRequest {
                await icons?.load(iconRequest)
            }
        }
    }

    /// The project to look up; `nil` while there is nothing to look up (no project, no store, the setting off), so
    /// switching the setting on starts the lookup.
    private var iconRequest: URL? {
        icons?.isEnabled == true ? projectURL : nil
    }

    private func initialsFace(in shape: RoundedRectangle) -> some View {
        shape
            .fill(palette.avatar(avatar))
            .overlay {
                Text(verbatim: initials)
                    .font((scale ?? environmentScale).font(initialsFont))
                    .foregroundStyle(palette.onSelection)
                    .lineLimit(1)
                    .minimumScaleFactor(Layout.projectRailInitialsMinimumScale)
                    // Clipped in the avatar's frame, so wide initials stop at the avatar's edge.
                    .frame(width: size, height: size)
                    .clipShape(shape)
            }
    }

    /// The project's icon in the avatar's shape (`ProjectIconFit`). One clip, one anti-aliased edge (RAILCORNER):
    /// - `.fill` (an opaque app icon): the icon alone, no plate under it, drawn `Layout.projectIconFillOverscan` larger
    ///   than the avatar, so its own edge and corners (transparent or exported on white) lie outside the clip. A plate
    ///   under it, clipped to the same shape, showed through the clip's partly covered edge pixels as a light fringe
    ///   at the corners, and through the icon's own rounded corners.
    /// - `.inset` (an icon with transparency): inset by `Layout.projectIconTransparentInset` on the white plate, with
    ///   the plate's hairline.
    @ViewBuilder
    private func iconFace(_ icon: CGImage, fit: ProjectIconFit, in shape: RoundedRectangle) -> some View {
        switch fit {
        case .fill:
            let side = size * (1 + Layout.projectIconFillOverscan)
            Image(decorative: icon, scale: 1)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fill)
                .frame(width: side, height: side)
                .frame(width: size, height: size)
                .clipShape(shape)
        case .inset:
            shape
                .fill(palette.projectIconPlate)
                .overlay {
                    Image(decorative: icon, scale: 1)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .padding(size * Layout.projectIconTransparentInset)
                        .frame(width: size, height: size)
                        .clipShape(shape)
                }
                .overlay { plateHairline(in: shape) }
        }
    }

    /// The inset icon's plate edge (ADR 2026-11-30 icon-plate-hairline): a `separator` hairline inside the avatar's
    /// shape (its corner radius), so the white plate keeps its outline on a white card or the light
    /// rail. The stroke is twice as wide and clipped to the shape, which leaves only its inner half.
    private func plateHairline(in shape: RoundedRectangle) -> some View {
        shape
            .stroke(palette.separator, lineWidth: Layout.projectIconPlateHairlineWidth * 2)
            .clipShape(shape)
    }
}
