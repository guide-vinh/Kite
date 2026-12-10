import CoreGraphics
import Foundation

/// Distances of a real-pointer click's approach (`PointerApproach`, F1HARNESS).
public extension Limits {
    /// Where the pointer starts before it moves onto the clicked point (as `HostedHand.move`: 3 left, 2 up). Small
    /// enough to stay on the same terminal line.
    static let pointerApproachOffset = CGVector(dx: -3, dy: -2)
    /// The moves before the one onto the point.
    static let pointerApproachSteps = 2
}
