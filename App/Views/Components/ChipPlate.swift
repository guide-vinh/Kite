import SwiftUI

/// The plate behind a Floating Glass chip (editor tab, terminal pill, navigator item), drawn as `ChipState` says:
/// nothing, the hover plate, the raised chip or the sunk chip, with `Layout.Radius.chip` corners.
///
/// The raised plate of the selected chip carries `matchedGeometryEffect` in `namespace` (one id per strip), so it moves
/// to the newly selected chip when the strip animates its selection (`Motion.chipMove`); with Reduce Motion it is not
/// matched and cross-fades in place instead.
struct ChipPlate: View {
    let state: ChipState
    /// The chip is the strip's selected one (it carries the moving plate even while pressed).
    let isSelected: Bool
    /// Shared by the strip's chips; `nil` draws the plate in place (the navigator).
    var namespace: Namespace.ID?
    /// What the chip sits on (picks the hover plate).
    var surface: ChipSurface = .glass

    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The one id of the moving plate inside a strip's namespace.
    static let matchedID = "selectedChip"

    var body: some View {
        if let fill = state.fill(on: surface, theme: palette.theme) {
            let plate = shape
                .fill(palette.asset(fill))
                .overlay { edge }
                .shadow(
                    color: state.castsShadow ? palette.chipShadow : palette.clear,
                    radius: Elevation.chip.layerRadius,
                    y: Elevation.chip.offsetY
                )
            if isSelected, let namespace, Motion.chipMoves(reduceMotion: reduceMotion) {
                plate.matchedGeometryEffect(id: Self.matchedID, in: namespace)
            } else {
                plate.transition(.opacity)
            }
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous)
    }

    @ViewBuilder private var edge: some View {
        if let edge = state.edge(theme: palette.theme) {
            shape.strokeBorder(palette.asset(edge), lineWidth: Layout.chipEdgeWidth)
        }
    }
}
