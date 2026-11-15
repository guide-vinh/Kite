/// The outline a terminal pill draws at rest (UX2-02): inactive pills were bare labels, so the strip read as scattered
/// words. At rest a pill gets a 1 pt `PanelStroke` edge (the token of the panels' own edges, in every theme, light and
/// dark); hover, pressed and selected draw their `ChipPlate` instead. Pure.
enum TerminalPillRestEdge {
    static func edge(for state: ChipState) -> ColorAssetName? {
        state == .rest ? .panelStroke : nil
    }
}
