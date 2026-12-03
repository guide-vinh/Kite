import AppKit

/// An `NSDraggingInfo` for the drag-destination methods of a terminal view: a private pasteboard and a source (`nil`:
/// a drag from another app, such as Finder). Nothing is dragged on screen. Not main-actor isolated: AppKit's protocol
/// is not.
final class FakeDraggingInfo: NSObject, NSDraggingInfo {
    let draggingPasteboard: NSPasteboard
    let draggingSource: Any?
    var draggingFormation: NSDraggingFormation = .default
    var animatesToDestination = false
    var numberOfValidItemsForDrop = 1

    @MainActor
    init(pasteboard: NSPasteboard, source: Any? = nil) {
        draggingPasteboard = pasteboard
        draggingSource = source
    }

    var draggingDestinationWindow: NSWindow? {
        nil
    }

    var draggingSourceOperationMask: NSDragOperation {
        .copy
    }

    var draggingLocation: NSPoint {
        .zero
    }

    var draggedImageLocation: NSPoint {
        .zero
    }

    var draggedImage: NSImage? {
        nil
    }

    var draggingSequenceNumber: Int {
        1
    }

    var springLoadingHighlight: NSSpringLoadingHighlight {
        .none
    }

    func slideDraggedImage(to _: NSPoint) {}

    func enumerateDraggingItems(
        options _: NSDraggingItemEnumerationOptions = [],
        for _: NSView?,
        classes _: [AnyClass],
        searchOptions _: [NSPasteboard.ReadingOptionKey: Any] = [:],
        using _: (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void
    ) {}

    func resetSpringLoading() {}
}

/// A private, named pasteboard for one test; released by `release()`.
@MainActor
enum TransferPasteboard {
    static func make() -> NSPasteboard {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("kite.test.transfer.\(UUID().uuidString)"))
        pasteboard.clearContents()
        return pasteboard
    }

    /// Writes `urls` as file URLs (one item each), as Finder's ⌘C or a file drag does, with `name` as text when given
    /// (Finder adds the file's name as text).
    static func write(fileURLs urls: [URL], name: String? = nil, to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        let items = urls.map { url in
            let item = NSPasteboardItem()
            item.setString(url.absoluteString, forType: .fileURL)
            return item
        }
        if let name, let first = items.first {
            first.setString(name, forType: .string)
        }
        pasteboard.writeObjects(items)
    }

    /// Image data only (the bytes are not an image; only the type is read).
    static func writeImage(to pasteboard: NSPasteboard, alsoText text: String? = nil) {
        pasteboard.clearContents()
        let item = NSPasteboardItem()
        item.setData(Data([0x89, 0x50, 0x4E, 0x47]), forType: .png)
        if let text {
            item.setString(text, forType: .string)
        }
        pasteboard.writeObjects([item])
    }

    /// Plain text only, as a copy from an editor or a web page puts it.
    static func write(text: String, to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}
