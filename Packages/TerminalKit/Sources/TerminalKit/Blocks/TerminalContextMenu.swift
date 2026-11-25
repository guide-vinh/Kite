import AppKit
import TerminalCore

/// The terminal views' context menu (brief 49 Peer 4, FR-TERM-23), the same on both engines: Copy, Copy Clean (step 50
/// A11, FR-TERM-70) and Paste (the views' own `copy:` / `copyClean:` / `paste:`), then Select Output of Last Command
/// and Copy Output of Last Command. Every item targets `view`, so it acts on the clicked terminal even when another
/// view has the keyboard; each is validated by the view (`validateUserInterfaceItem`). On a printed image path (G11,
/// FR-TERM-100) Open Image and Quick Look come first, each carrying that path (`TerminalImageMenuPayload`).
@MainActor
enum TerminalContextMenu {
    static func make(for view: NSView, image: TerminalImagePath? = nil) -> NSMenu {
        let menu = NSMenu()
        if let image {
            for (title, action) in [
                (TerminalBlockStrings.openImage, TerminalContextMenuAction.openImage),
                (TerminalBlockStrings.quickLook, TerminalContextMenuAction.quickLookImage),
            ] {
                let entry = item(title, action, view)
                entry.representedObject = TerminalImageMenuPayload(image)
                menu.addItem(entry)
            }
            menu.addItem(.separator())
        }
        menu.addItem(item(TerminalBlockStrings.copy, #selector(NSText.copy(_:)), view))
        menu.addItem(item(TerminalBlockStrings.copyClean, TerminalContextMenuAction.copyClean, view))
        menu.addItem(item(TerminalBlockStrings.paste, #selector(NSText.paste(_:)), view))
        menu.addItem(.separator())
        menu.addItem(item(TerminalBlockStrings.selectLastOutput, TerminalContextMenuAction.selectLastOutput, view))
        menu.addItem(item(TerminalBlockStrings.copyLastOutput, TerminalContextMenuAction.copyLastOutput, view))
        return menu
    }

    private static func item(_ title: String, _ action: Selector, _ target: NSView) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = target
        return item
    }
}
