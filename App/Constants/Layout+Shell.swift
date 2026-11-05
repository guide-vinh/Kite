import AppKit

/// Floating Glass shell metrics (brief 27 round 2, direction 1, piece 1): the glass shell holds the rail and the
/// sidebar; the editor and the terminal are floating rounded panels on it (`FloatingPanelView`).
///
/// **Provisional until `docs/design/floating-glass/spec.md`.** The values are taken from the direction-1 mock
/// (`scratchpad/ui/r6-r2-directions/1-*.png`); every panel value is read from here only, so the spec changes these
/// lines and nothing else. The structural switches (`shellPanelsHaveGutter`, `shellPanelsHaveShadow`) are here too.
extension Layout {
    /// Whether the panels stand off the window edges and each other (`false`: panels touch, flush layout).
    static let shellPanelsHaveGutter = true
    /// Whether the panels cast a shadow on the shell.
    static let shellPanelsHaveShadow = true
    /// Space between a panel and the window edge (top, trailing, bottom) when `shellPanelsHaveGutter`.
    static let shellPanelGutter: CGFloat = 8
    /// Space between a panel and the sidebar column on its leading side when `shellPanelsHaveGutter`.
    static let shellPanelLeadingGutter: CGFloat = 0
    /// Space between the editor panel and the terminal panel when `shellPanelsHaveGutter` (half on each side of the
    /// split view's divider, which is drawn clear).
    static let shellPanelSpacing: CGFloat = 8
    /// The panels' corner radius (continuous corners).
    static let shellPanelCornerRadius: CGFloat = 10
    /// The panels' hairline border (the theme's `Separator`).
    static let shellPanelHairlineWidth: CGFloat = 1
    /// Blur radius of the panel shadow (colour and alpha: the `PanelShadow` token). Drawn by its own layer with an
    /// explicit shadow path, so the panel content (SwiftTerm, the editor) is never rendered offscreen for it.
    static let shellPanelShadowRadius: CGFloat = 6
    /// Downward offset of the panel shadow.
    static let shellPanelShadowOffsetY: CGFloat = 1
    /// Elevation of the raised chips (selected editor tab, selected terminal pill; built in piece 2): shadow radius.
    static let shellChipShadowRadius: CGFloat = 2

    /// Where the editor (main) panel sits inside its split-view pane.
    static var shellMainPanelInsets: NSEdgeInsets {
        shellPanelInsets(top: shellPanelGutter, bottom: shellPanelSpacing / 2)
    }

    /// Where the terminal (bottom) panel sits inside its split-view pane.
    static var shellBottomPanelInsets: NSEdgeInsets {
        shellPanelInsets(top: shellPanelSpacing / 2, bottom: shellPanelGutter)
    }

    private static func shellPanelInsets(top: CGFloat, bottom: CGFloat) -> NSEdgeInsets {
        guard shellPanelsHaveGutter else {
            return NSEdgeInsetsZero
        }
        return NSEdgeInsets(top: top, left: shellPanelLeadingGutter, bottom: bottom, right: shellPanelGutter)
    }
}
