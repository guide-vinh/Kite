import SwiftUI

/// The sparkline's path: one point per value, evenly spaced across the rect, each value clamped to 0…1.
struct MenuBarSparklineShape: Shape {
    let points: [Double]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard points.count > 1 else {
            return path
        }
        let step = rect.width / CGFloat(points.count - 1)
        for (index, value) in points.enumerated() {
            let point = CGPoint(
                x: rect.minX + step * CGFloat(index),
                y: rect.maxY - rect.height * CGFloat(min(1, max(0, value)))
            )
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        return path
    }
}
