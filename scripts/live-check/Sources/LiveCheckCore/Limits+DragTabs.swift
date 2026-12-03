import CoreGraphics
import Foundation

/// Counts of the DRAGTABS check (`DT.move`).
public extension Limits {
    /// The moves of a pointer drag between its ends.
    static let pointerDragSteps = 30
    /// How far (points) the cursor may be from where the drag put it before the drag counts as taken over.
    static let pointerDragTolerance: CGFloat = 2
    /// Where in the editor strip a pill is dropped: this far right of the strip's leading edge (on its first slot).
    static let dragTabsEditorDropInset: CGFloat = 40
}
