import CoreGraphics

/// Where the main column's panels and the editor's tab band go while the sidebar is hidden (FR-LAY-07):
/// the traffic lights either sit over the main panel's top row (no rail: the band starts after them, as before) or
/// fully on the shell's glass before it, at least `Layout.windowButtonsPanelGap` from the panel. With the collapsed
/// rail the panel's leading edge used to fall under the zoom button; the panels then move right by `panelShift`.
/// Pure: window x positions in, lengths out.
struct SidebarHiddenMainLayout: Equatable {
    /// Extra leading space before the main and bottom panels (the shell's glass shows there).
    let panelShift: CGFloat
    /// The tab band's leading inset inside the main panel: room for the traffic lights over it, 0 when they are not.
    let tabBandInset: CGFloat

    /// - Parameters:
    ///   - window: the window's traffic lights (window x, `TitlebarGeometry(window:)`).
    ///   - contentLeadingEdge: window x where the split view starts (the rail column's width, 0 without a rail).
    ///   - panelGutter: the gutter before the main panel inside the split view.
    ///   - gap: the least gap between the zoom button and a panel after it.
    static func resolve(
        window: TitlebarGeometry,
        contentLeadingEdge: CGFloat,
        panelGutter: CGFloat = Layout.panelGutter,
        gap: CGFloat = Layout.windowButtonsPanelGap
    ) -> Self {
        let panelEdge = contentLeadingEdge + panelGutter
        if panelEdge <= window.buttonsLeadingEdge {
            // The lights sit over the panel's top row: the band starts after them.
            return Self(panelShift: 0, tabBandInset: window.leadingInset)
        }
        let clearance = window.buttonsTrailingEdge + gap
        return Self(panelShift: max(0, clearance - panelEdge), tabBandInset: 0)
    }
}
