import CoreGraphics

/// Where the viewport's top edge is, in text terms: a line and how far below that line's top the edge sits. Kept
/// across a configuration change, which lays the text out again (`EditorController+TopLine`).
struct EditorScrollAnchor: Equatable {
    /// The 0-based line at the top edge of the viewport.
    let line: Int
    /// Points from the top of `line` down to the viewport's top edge (0 when the line starts exactly there; negative
    /// when the edge is above the first line, in the text container's inset).
    let offset: CGFloat
}
