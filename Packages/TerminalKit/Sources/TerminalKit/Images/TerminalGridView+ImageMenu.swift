import AppKit
import TerminalCore

/// G11: the context menu's Open Image and Quick Look on Kite's own view: the image path under the right-click
/// (`TerminalLinkHit`, so an OSC 8 link or a URL on the same cells wins), shown as a ⌘-click shows it.
extension TerminalGridView: TerminalImageMenuActions {
    /// The image path under `event`; `nil` off the text or on any other link.
    func imagePath(under event: NSEvent) -> TerminalImagePath? {
        guard !drawnRows.isEmpty else {
            return nil
        }
        let position = textPosition(at: convert(event.locationInWindow, from: nil), granularity: .word)
        return TerminalLinkHit.link(at: position, in: engine.reader())?.imagePath
    }

    @objc func openImageFromMenu(_ sender: Any?) {
        if let image = TerminalImageMenuPayload.request(from: sender) {
            openImagePath(image, action: .view)
        }
    }

    @objc func quickLookImageFromMenu(_ sender: Any?) {
        if let image = TerminalImageMenuPayload.request(from: sender) {
            openImagePath(image, action: .quickLook)
        }
    }
}
