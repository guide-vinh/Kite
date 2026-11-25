import AppKit
import TerminalCore

/// G11: the context menu's Open Image and Quick Look on the SwiftTerm view, reported like a ⌘-click
/// (`onImagePathClick`) with their action.
extension KiteTerminalView: TerminalImageMenuActions {
    @objc func openImageFromMenu(_ sender: Any?) {
        if let image = TerminalImageMenuPayload.request(from: sender) {
            onImagePathClick?(image, .view)
        }
    }

    @objc func quickLookImageFromMenu(_ sender: Any?) {
        if let image = TerminalImageMenuPayload.request(from: sender) {
            onImagePathClick?(image, .quickLook)
        }
    }
}
