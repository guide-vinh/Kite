import AppKit

/// The fill an `NSAlert` capture is flattened onto (`SnapshotRenderer.render(backdrop:)`). The alert's background is a
/// visual effect view that `cacheDisplay` leaves transparent, so a dark alert came out as white text on the PNG's
/// white (RV-REL): the window background colour in the alert's appearance stands in for it.
@MainActor
enum AlertBackdrop {
    static func color(_ appearance: NSAppearance.Name) -> CGColor {
        var color = NSColor.windowBackgroundColor.cgColor
        NSAppearance(named: appearance)?.performAsCurrentDrawingAppearance {
            color = NSColor.windowBackgroundColor.cgColor
        }
        return color
    }
}
