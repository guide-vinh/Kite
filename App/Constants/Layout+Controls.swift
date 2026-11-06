import CoreGraphics

/// Floating Glass control metrics and the inactive-window dimming (`docs/design/floating-glass/spec.md` §7, §9;
/// handoff item 13).
extension Layout {
    // MARK: Icon button

    /// Width and height of an icon button (`IconButtonStyle`).
    static let iconButtonSize: ScalableLength = 24
    /// A disabled icon button.
    static let iconButtonDisabledOpacity: Double = 0.5

    // MARK: Inactive window (`InactiveWindowDimming`)

    /// Chrome glyphs while the window is not key.
    static let inactiveChromeGlyphOpacity: Double = 0.5
    /// The selected editor tab or terminal pill while the window is not key.
    static let inactiveSelectedTabOpacity: Double = 0.6
    /// The other tabs and pills while the window is not key.
    static let inactiveTabOpacity: Double = 0.4
    /// The editor's path bar while the window is not key.
    static let inactiveBreadcrumbOpacity: Double = 0.8
}
