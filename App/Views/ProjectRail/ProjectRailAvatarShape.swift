import SwiftUI

/// A rail avatar's outline: the continuous rounded square minus its badges' cut-outs (`ProjectRailBadge`), so the
/// rings show the real surface behind the tile instead of a colour painted to match it.
struct ProjectRailAvatarShape: Shape {
    /// Circles to cut out, in the shape's own coordinates (origin top-left).
    var cutouts: [CGRect] = []
    /// The rounded square's corner radius (`Layout.Radius.avatar` for the rail's 32 pt avatar).
    var cornerRadius: CGFloat = Layout.Radius.avatar

    func path(in rect: CGRect) -> Path {
        let outline = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).path(in: rect)
        guard !cutouts.isEmpty else {
            return outline
        }
        var holes = Path()
        for cutout in cutouts {
            holes.addEllipse(in: cutout.offsetBy(dx: rect.minX, dy: rect.minY))
        }
        return outline.subtracting(holes)
    }
}
