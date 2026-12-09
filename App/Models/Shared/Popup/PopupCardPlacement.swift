import CoreGraphics

/// Where an anchored popup card sits (ADR 0037): its top-leading corner in the window's content, from the window's top
/// edge, its width and the tallest it may be (`PopupGeometry.room`).
struct PopupCardPlacement: Sendable, Equatable {
    let origin: CGPoint
    let width: CGFloat
    let maxHeight: CGFloat
}
