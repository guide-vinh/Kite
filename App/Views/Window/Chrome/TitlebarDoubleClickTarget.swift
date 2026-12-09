import AppKit

/// Which double clicks count as a double click on a window's empty title band (TITLEZOOM). Pure: the monitor
/// (`TitlebarDoubleClickMonitor`) passes it the window's numbers and what the window's hit test found at the point.
///
/// The band is the title bar's height (the window's content runs under it, `fullSizeContentView`) and, in a window
/// with a toolbar (the project windows), the panel gutter too: there the top row of the floating panels starts one
/// gutter down (`Layout.panelGutter`), so its empty space reaches below the title bar.
///
/// Empty means the window's own hit test (`NSView.hitTest`, the view AppKit would give the click to) found either a
/// window-drag view (`WindowDragView`: the gutter band and the empty strip space, behind every SwiftUI control) or the
/// title bar's own chrome outside any control (not the traffic lights). Anything else in the content (a SwiftUI tab,
/// button or pill answers as its hosting view; a field, the editor, the terminal) keeps its own click. No accessibility
/// lookup: SwiftUI builds its accessibility elements only for an assistive app, so it cannot tell a tab from empty
/// space on a Mac without one (`TitlebarDoubleClickHitTestTests`).
enum TitlebarDoubleClickTarget {
    /// What the window's hit test found at the point.
    struct Hit: Equatable {
        /// The view is a `WindowDragView`.
        var isDragArea: Bool
        /// The view is the window's content view or inside it.
        var isInContent: Bool
        /// The view or one of its ancestors is a control (`NSControl`, as the traffic lights).
        var isInControl: Bool
    }

    /// The band's height in points, from the window's top edge.
    static func bandHeight(titlebarHeight: CGFloat, hasToolbar: Bool) -> CGFloat {
        titlebarHeight + (hasToolbar ? Layout.panelGutter : 0)
    }

    /// Whether a point `distanceFromTop` points below the window's top edge lies in the band.
    static func isInBand(distanceFromTop: CGFloat, bandHeight: CGFloat) -> Bool {
        distanceFromTop >= 0 && distanceFromTop < bandHeight
    }

    /// Whether a click is a plain double click (a held modifier key keeps the click's own meaning).
    static func isPlainDoubleClick(clickCount: Int, modifiers: NSEvent.ModifierFlags) -> Bool {
        clickCount == 2 && modifiers.intersection([.command, .control, .option, .shift]).isEmpty
    }

    /// Whether the hit leaves the point empty: a window-drag view, or title-bar chrome outside any control.
    static func isEmpty(_ hit: Hit) -> Bool {
        if hit.isDragArea {
            return true
        }
        return !hit.isInContent && !hit.isInControl
    }
}
