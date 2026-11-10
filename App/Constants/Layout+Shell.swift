import AppKit

/// Floating Glass shell metrics (`docs/design/floating-glass/spec.md` §2, §3, §5): the glass shell holds the rail and
/// the sidebar; the editor and the terminal are floating rounded panels on it (`FloatingPanelView`). Shadows:
/// `Elevation`; the panels' corner radius: `Layout.Radius.panel`.
extension Layout {
    /// Gutter between a panel and what is around it: the sidebar column on the leading side, the window edges on the
    /// others, and the other panel (half of it on each side of the split view's divider, which is drawn clear and
    /// only keeps its hit area).
    static let panelGutter: CGFloat = 8
    /// The panels' inner border (`PanelStroke`).
    static let panelStrokeWidth: CGFloat = 1
    /// How far down from the window's top edge the `ShellGlow` sky reaches (fully clear at this height).
    static let shellGlowHeight: CGFloat = 440
    /// The share of `shellGlowHeight` over which the glow is held at full strength before it fades.
    static let shellGlowHoldFraction: CGFloat = 0.28

    /// Where the editor (main) panel sits inside its split-view pane.
    static var shellMainPanelInsets: NSEdgeInsets {
        shellPanelInsets(top: panelGutter, bottom: panelGutter / 2)
    }

    /// Where the editor (main) panel sits while the Terminal tool window is hidden: a full gutter at the bottom too.
    static var shellMainPanelAloneInsets: NSEdgeInsets {
        shellPanelInsets(top: panelGutter, bottom: panelGutter)
    }

    /// Where the terminal (bottom) panel sits inside its split-view pane.
    static var shellBottomPanelInsets: NSEdgeInsets {
        shellPanelInsets(top: panelGutter / 2, bottom: panelGutter)
    }

    /// Where the terminal (bottom) panel sits while it is maximized (the main panel hidden): a full gutter at the top.
    static var shellBottomPanelAloneInsets: NSEdgeInsets {
        shellPanelInsets(top: panelGutter, bottom: panelGutter)
    }

    private static func shellPanelInsets(top: CGFloat, bottom: CGFloat) -> NSEdgeInsets {
        NSEdgeInsets(top: top, left: panelGutter, bottom: bottom, right: panelGutter)
    }
}
