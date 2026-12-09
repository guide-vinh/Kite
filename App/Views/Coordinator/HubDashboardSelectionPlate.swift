import SwiftUI

/// The selected Supervisor row's plate (HUBV2): the sessions board's raised chip, `PressedFill` with a `PanelStroke`
/// edge.
struct HubDashboardSelectionPlate: View {
    @Environment(\.palette) private var palette

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous)
        shape
            .fill(palette.pressedFill)
            .overlay {
                shape.strokeBorder(palette.panelStroke, lineWidth: Layout.hairlineWidth)
            }
    }
}
