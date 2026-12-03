import SwiftUI

/// A chip's outline at rest (`TerminalPillRestEdge`, UX2-02): a 1 pt `PanelStroke` edge while the chip is neither
/// selected, hovered nor pressed, nothing otherwise (the `ChipPlate` shows those states). The editor strip's chips
/// draw it as the terminal panel's pills do (TERMTAB): a rest chip keeps room for its close button, and without an
/// edge that room read as a wide gap before the next chip.
struct ChipRestEdge: View {
    let state: ChipState

    @Environment(\.palette) private var palette

    var body: some View {
        if let edge = TerminalPillRestEdge.edge(for: state) {
            RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous)
                .strokeBorder(palette.asset(edge), lineWidth: Layout.chipEdgeWidth)
        }
    }
}
