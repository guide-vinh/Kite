import AppKit
import TerminalCore

/// The context menu's image items (G11, FR-TERM-100) both terminal views implement: Open Image and Quick Look on the
/// image path under the right-click. Each item carries that path (`TerminalImageMenuPayload`), so it acts on the
/// clicked text even if the output moved meanwhile.
@MainActor @objc protocol TerminalImageMenuActions {
    func openImageFromMenu(_ sender: Any?)
    func quickLookImageFromMenu(_ sender: Any?)
}

/// The image path a context menu item acts on (its `representedObject`).
final class TerminalImageMenuPayload: NSObject {
    let image: TerminalImagePath

    init(_ image: TerminalImagePath) {
        self.image = image
    }

    /// The path carried by `sender` (a menu item of `TerminalContextMenu`).
    @MainActor
    static func request(from sender: Any?) -> TerminalImagePath? {
        ((sender as? NSMenuItem)?.representedObject as? TerminalImageMenuPayload)?.image
    }
}
