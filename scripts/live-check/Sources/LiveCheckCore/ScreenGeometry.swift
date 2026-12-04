import CoreGraphics
import Foundation

/// One display as the harness sees it (SECONDSCREEN): its Quartz display id and its frame and visible frame in Cocoa
/// global coordinates (origin at the bottom-left of the primary screen, the one at `(0, 0)` with the menu bar; y up).
/// AX and CGWindowList use Quartz global coordinates instead (origin at the primary screen's top-left; y down):
/// `ScreenCoordinates` converts between the two.
public struct ScreenGeometry: Sendable, Equatable {
    public let displayID: UInt32
    public let frame: CGRect
    public let visibleFrame: CGRect

    public init(displayID: UInt32, frame: CGRect, visibleFrame: CGRect) {
        self.displayID = displayID
        self.frame = frame
        self.visibleFrame = visibleFrame
    }

    /// Area in points, for "the largest screen".
    public var area: CGFloat {
        frame.width * frame.height
    }
}
