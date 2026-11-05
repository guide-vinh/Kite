import SwiftUI

/// Draws a `ProjectRailPlate` in `shape`: its fill, its 1 pt inner edge (a centred stroke of twice the width, clipped
/// to the shape, so it also follows the tile plate's badge bumps) and the chip shadow when it casts one.
struct ProjectRailPlateView<PlateShape: Shape>: View {
    let plate: ProjectRailPlate
    let shape: PlateShape
    @Environment(\.palette) private var palette

    var body: some View {
        if let fill = plate.fill {
            shape
                .fill(palette.asset(fill))
                .overlay { edge }
                .shadow(
                    color: plate.castsShadow ? palette.chipShadow : palette.clear,
                    radius: Elevation.chip.layerRadius,
                    y: Elevation.chip.offsetY
                )
        }
    }

    @ViewBuilder private var edge: some View {
        if let edge = plate.edge {
            shape
                .stroke(palette.asset(edge), lineWidth: Layout.panelStrokeWidth * 2)
                .clipShape(shape)
        }
    }
}
