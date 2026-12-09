import CoreGraphics

/// Records where a popup card last sat, from the window's top-leading corner, and the size of the branch popup's error
/// message: most of a card has no AppKit view to measure from outside. Only tests install one
/// (`\.popupCardFrameProbe`).
@MainActor
final class PopupCardFrameProbe {
    private(set) var frame: CGRect?
    private(set) var errorMessage: CGSize?

    func placed(_ frame: CGRect) {
        self.frame = frame
    }

    func placedErrorMessage(_ size: CGSize) {
        errorMessage = size
    }
}
