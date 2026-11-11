import CoreGraphics

/// One on-screen window of the copy (from `CGWindowListCopyWindowInfo`).
struct CopyWindow: Sendable {
    let id: CGWindowID
    let title: String?
    /// Global screen coordinates, top-left origin.
    let bounds: CGRect
}
