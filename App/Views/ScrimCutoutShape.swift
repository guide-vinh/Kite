import SwiftUI

/// The whole rectangle but for `cutout` (even-odd fill): masks the scrim, so what sits under `cutout` is not dimmed.
/// `cutout` is in the shape's own coordinates.
struct ScrimCutoutShape: Shape {
    let cutout: CGRect
    let cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(
            in: cutout,
            cornerSize: CGSize(width: cornerRadius, height: cornerRadius),
            style: .continuous
        )
        return path
    }
}
