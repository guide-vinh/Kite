import CoreGraphics
import Foundation

/// SECONDSCREEN: Cocoa global coordinates (origin bottom-left of the primary screen, y up; `NSScreen.frame`,
/// `NSWindow.frame`) against Quartz global coordinates (origin top-left of the primary screen, y down; AX positions,
/// `kCGWindowBounds`, CGEvent locations). Only the primary screen's height links the two, whatever screen a rectangle
/// sits on: a screen above the primary has negative Quartz y, one below it negative Cocoa y. Pure, tested.
public enum ScreenCoordinates {
    /// The primary screen: the one whose Cocoa frame starts at `(0, 0)`, else the first.
    public static func primary(of screens: [ScreenGeometry]) -> ScreenGeometry? {
        screens.first { $0.frame.origin == .zero } ?? screens.first
    }

    /// A Cocoa rectangle in Quartz coordinates (the conversion is its own inverse).
    public static func quartz(fromCocoa rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// A Quartz rectangle in Cocoa coordinates.
    public static func cocoa(fromQuartz rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        quartz(fromCocoa: rect, primaryHeight: primaryHeight)
    }

    /// The screen that holds most of `rect` (Quartz coordinates: an AX frame or window bounds), `nil` when it lies
    /// on none.
    public static func screen(holdingQuartz rect: CGRect, in screens: [ScreenGeometry]) -> ScreenGeometry? {
        guard let primary = primary(of: screens) else { return nil }
        let cocoaRect = cocoa(fromQuartz: rect, primaryHeight: primary.frame.height)
        var best: (screen: ScreenGeometry, overlap: CGFloat)?
        for screen in screens {
            let overlap = screen.frame.intersection(cocoaRect)
            let area = overlap.isNull ? 0 : overlap.width * overlap.height
            if area > (best?.overlap ?? 0) {
                best = (screen, area)
            }
        }
        return best?.screen
    }

    /// `screen`'s frame in Quartz coordinates.
    public static func quartzFrame(of screen: ScreenGeometry, in screens: [ScreenGeometry]) -> CGRect {
        quartz(fromCocoa: screen.frame, primaryHeight: primaryHeight(screens, fallback: screen))
    }

    /// `screen`'s visible frame (without menu bar and Dock) in Quartz coordinates, for AX moves and pointer events.
    public static func quartzVisibleFrame(of screen: ScreenGeometry, in screens: [ScreenGeometry]) -> CGRect {
        quartz(fromCocoa: screen.visibleFrame, primaryHeight: primaryHeight(screens, fallback: screen))
    }

    /// Whether `rect` (Quartz) lies wholly on `screen`'s frame.
    public static func lies(_ rect: CGRect, on screen: ScreenGeometry, in screens: [ScreenGeometry]) -> Bool {
        quartzFrame(of: screen, in: screens).contains(rect)
    }

    private static func primaryHeight(_ screens: [ScreenGeometry], fallback: ScreenGeometry) -> CGFloat {
        primary(of: screens)?.frame.height ?? fallback.frame.height
    }
}
