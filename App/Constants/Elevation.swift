import CoreGraphics

/// The Floating Glass elevation levels (`docs/design/floating-glass/spec.md` §4): two shadows per level, one tight
/// contact shadow (`ChipShadow`) and one ambient shadow. Pieces add the chip and popover levels as they draw them.
enum Elevation {
    /// `CALayer.shadowRadius` per point of design blur (`ElevationShadow.layerRadius`).
    static let layerRadiusPerBlur: CGFloat = 0.5

    /// Level 1 (editor / terminal panel): the contact shadow, in `ChipShadow`.
    static let panelContact = ElevationShadow(offsetY: 1, blur: 3)
    /// Level 1 at rest: the ambient shadow, in `PanelShadow`.
    static let panelResting = ElevationShadow(offsetY: 4, blur: 12)
    /// Level 1 with keyboard focus inside the panel: the ambient shadow, in `PanelShadow`.
    static let panelFocused = ElevationShadow(offsetY: 10, blur: 28)
    /// Level 2 (a raised chip: the selected editor tab, terminal pill or navigator item): its one shadow, in
    /// `ChipShadow`.
    static let chip = ElevationShadow(offsetY: 1, blur: 2)
}
