import CoreGraphics

/// The insertion line of a tab drag (DRAGTABS): a vertical accent bar in the gap where the dragged tab would drop, as
/// tall as the strip's chips, like the project rail's line turned upright.
extension Layout {
    /// The line's width (the rail line's thickness).
    static let tabStripInsertionLineWidth: CGFloat = 2
    /// The line's corner radius.
    static let tabStripInsertionLineRadius: CGFloat = 1
    /// How far (points) the pointer moves with the button down on a chip before the chip's drag session starts
    /// (`ChipPointerMonitor`); a shorter move stays a click.
    static let tabDragStartDistance: CGFloat = 4
}
