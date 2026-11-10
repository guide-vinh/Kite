import AppKit

/// The screen a test window that is ordered on screen is constrained to (step 41b), instead of the screen it lands on.
/// AppKit shrinks a window taller than its screen's visible area when the window is ordered front, and that area
/// follows the machine: which display is main, the menu bar, the Dock's size. The find shots (`find-*`) order the
/// window front, so their height followed the machine (1718, 1724 or 1728 px between runs). The height is the one the
/// reference renders (`reference-r40-run1`, 1724 px at 2×) were drawn with; origin and width are this machine's
/// built-in display as measured on 2026-11-10 (1512 × 982 pt, Dock at the bottom), the same height. A window narrower
/// than the area keeps its width, so only the height reaches a render.
enum SnapshotScreen {
    static let visibleFrame = NSRect(x: 0, y: 87, width: 1512, height: 862)

    /// `frame` constrained the way `NSWindow.constrainFrameRect(_:to:)` does for a resizable window, against
    /// `visibleFrame`: no taller than the area (the top edge stays), then moved down and up into it.
    static func constrain(_ frame: NSRect) -> NSRect {
        var rect = frame
        if rect.height > visibleFrame.height {
            rect.origin.y += rect.height - visibleFrame.height
            rect.size.height = visibleFrame.height
        }
        if rect.maxY > visibleFrame.maxY {
            rect.origin.y = visibleFrame.maxY - rect.height
        }
        if rect.minY < visibleFrame.minY {
            rect.origin.y = visibleFrame.minY
        }
        return rect
    }
}
