import SwiftUI

/// Draws one `BranchButtonPlateState`.
struct BranchButtonPlate: View {
    let state: BranchButtonPlateState
    @Environment(\.palette) private var palette

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.crumb, style: .continuous)
    }

    var body: some View {
        if let fill = state.fill {
            shape
                .fill(palette.asset(fill))
                .overlay {
                    if let edge = state.edge(theme: palette.theme) {
                        shape.strokeBorder(palette.asset(edge), lineWidth: Layout.chipEdgeWidth)
                    }
                }
                .shadow(
                    color: state.castsShadow ? palette.chipShadow : palette.clear,
                    radius: Elevation.chip.layerRadius,
                    y: Elevation.chip.offsetY
                )
                .overlay {
                    if state.showsFocusRing {
                        ring
                    }
                }
        }
    }

    private var ring: some View {
        let width = Layout.branchButtonFocusRingWidth
        return RoundedRectangle(cornerRadius: Layout.Radius.crumb + width, style: .continuous)
            .strokeBorder(palette.asset(.accentColor), lineWidth: width)
            .padding(-width)
    }
}
