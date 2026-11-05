import SwiftUI

/// A tile's plate: the 40 pt continuous rounded square (radius 12) joined with its badges' ring circles, so a badge on
/// the plate's corner sits fully on the plate surface (as in renders 01/02) and the plate's fade covers it in the same
/// stroke, instead of a ring painted to match.
struct ProjectRailPlateShape: Shape {
    /// Circles to join, in the shape's own coordinates (origin top-left).
    var bumps: [CGRect] = []

    func path(in rect: CGRect) -> Path {
        let plate = RoundedRectangle(cornerRadius: Layout.projectRailPlateRadius, style: .continuous).path(in: rect)
        guard !bumps.isEmpty else {
            return plate
        }
        var circles = Path()
        for bump in bumps {
            circles.addEllipse(in: bump.offsetBy(dx: rect.minX, dy: rect.minY))
        }
        return plate.union(circles)
    }
}
