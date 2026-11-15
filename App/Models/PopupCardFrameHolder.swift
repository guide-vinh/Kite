import CoreGraphics

/// Where a popup card sits, from the window content's top-leading corner, kept by `QuickOpenCard` for its scrim
/// (`QuickOpenScrimView`), so a click on the card never counts as a click outside it. A reference rather than state,
/// so a frame change (the appear animation) does not render the card again.
@MainActor
final class PopupCardFrameHolder {
    var frame: CGRect?
}
