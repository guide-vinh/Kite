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

/// Distances of the real-pointer pass (`DT.pointer`).
public extension Limits {
    /// How far the window is dragged by its empty strip space.
    static let dtPointerMove: CGFloat = 40
    /// How far the column divider is dragged left, then back right. Small enough that both widths stay inside the
    /// sidebar's allowed range at the default width on a 1024 pt wide screen (a hosted runner), where the sidebar
    /// may not grow past what leaves the main area its preferred width.
    static let dtPointerDividerMove: CGFloat = 20
    /// Where a drag grabs empty strip space: this far right of the last chip.
    static let dtPointerEmptyInset: CGFloat = 30
    /// How far before a chip's trailing edge a drop lands (the slot after it).
    static let dtPointerDropInset: CGFloat = 4
    /// The largest difference (points) between two frames still read as unchanged, or a move read as the dragged one.
    static let dtPointerFrameTolerance: CGFloat = 2
}
