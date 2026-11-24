import CoreGraphics
import Foundation

/// The check made before EVERY synthetic event: the frontmost app is the copy (PID and bundle id), and for a mouse
/// event the topmost window under the point belongs to the copy. `extraFrontmostPID` is the tool's own PID, allowed
/// as frontmost only inside L6 / L9d (the tool activates itself as the "other app", then clicks the copy's visible
/// window once: the very behaviour under test).
public struct FrontmostGuard: Sendable, Equatable {
    public let copyPID: Int32
    public let copyBundleID: String
    public var extraFrontmostPID: Int32?

    public init(copyPID: Int32, copyBundleID: String, extraFrontmostPID: Int32? = nil) {
        self.copyPID = copyPID
        self.copyBundleID = copyBundleID
        self.extraFrontmostPID = extraFrontmostPID
    }

    public enum Decision: Sendable, Equatable {
        case allow
        case frontmostIsNotCopy(String)
        case pointNotOnCopy(String)
    }

    public func decide(frontPID: Int32?, frontBundleID: String?, topmostPIDAtPoint: Int32?? = nil) -> Decision {
        let frontIsCopy = frontPID == copyPID && frontBundleID == copyBundleID
        let frontIsExtra = extraFrontmostPID != nil && frontPID == extraFrontmostPID
        guard frontIsCopy || frontIsExtra else {
            return .frontmostIsNotCopy(
                "frontmost is \(frontBundleID ?? "none") pid \(frontPID.map(String.init) ?? "-")"
            )
        }
        if let topmost = topmostPIDAtPoint, topmost != copyPID {
            return .pointNotOnCopy("the window under the point belongs to pid \(topmost.map(String.init) ?? "none")")
        }
        return .allow
    }
}

/// One on-screen window, front to back as `CGWindowListCopyWindowInfo` lists them.
public struct ScreenWindow: Sendable, Equatable {
    public let ownerPID: Int32
    public let layer: Int
    public let bounds: CGRect
    public let alpha: Double

    public init(ownerPID: Int32, layer: Int, bounds: CGRect, alpha: Double) {
        self.ownerPID = ownerPID
        self.layer = layer
        self.bounds = bounds
        self.alpha = alpha
    }

    /// Windows at or above this layer (menu bar 24, Dock 20 sit below; the cursor and screen savers above) are not
    /// counted as covering the point: the cursor's own window would always win.
    static let ignoredLayer = 1000

    /// The owner of the frontmost visible window containing `point`.
    public static func topmostOwner(at point: CGPoint, in windows: [ScreenWindow]) -> Int32? {
        windows.first { $0.alpha > 0 && $0.layer < ignoredLayer && $0.bounds.contains(point) }?.ownerPID
    }
}

/// Focus losses of the run: a loss stops the check; the third ends the run (brief LC1).
public struct FocusLossBudget: Sendable, Equatable {
    public private(set) var losses: [String] = []
    public let limit: Int

    public init(limit: Int = Limits.focusLossesEndingRun) {
        self.limit = limit
    }

    /// Records a loss; returns true when the run must stop.
    public mutating func record(_ reason: String) -> Bool {
        losses.append(reason)
        return losses.count >= limit
    }

    public var isExhausted: Bool {
        losses.count >= limit
    }
}
