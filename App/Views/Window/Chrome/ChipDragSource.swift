import AppKit

/// A chip's AppKit drag (DRAGTABS): the dragged tab's `TabStripDragState.payload(of:)` under Kite's tab-drag type
/// (`TabStripDragItem.type`), so the strips' drop zones (`TabStripDropDelegate`) take it as they took `.onDrag`'s.
/// `begin` tells the workspace which tab is dragged, then starts the session from `view` with the chip's picture under
/// the pointer. The session moves within Kite only (`.move` in the app, nothing outside), and ending it ends the drag
/// state (no line left behind).
@MainActor
final class ChipDragSource: NSObject, NSDraggingSource {
    let item: TabStripDragState.Item
    /// The strip the chip is in.
    let strip: TabStripDragState.Strip
    let handler: TabStripDragHandler
    /// The press of the session in flight.
    private var press: TimeInterval?

    init(item: TabStripDragState.Item, strip: TabStripDragState.Strip, handler: TabStripDragHandler) {
        self.item = item
        self.strip = strip
        self.handler = handler
    }

    /// The pasteboard item of the drag (`internal` for tests).
    func pasteboardItem() -> NSPasteboardItem {
        let pasteboardItem = NSPasteboardItem()
        let type = NSPasteboard.PasteboardType(TabStripDragItem.type.identifier)
        pasteboardItem.setData(Data(TabStripDragState.payload(of: item).utf8), forType: type)
        return pasteboardItem
    }

    /// Starts the drag from `view` (the chip's area) with `event` (the drag event that crossed the start distance) of
    /// the press `press` (its mouse-down's timestamp), when the workspace began it.
    func begin(from view: NSView, with event: NSEvent, press: TimeInterval) {
        guard handler.begin(item, strip, press) else {
            return
        }
        self.press = press
        let draggingItem = NSDraggingItem(pasteboardWriter: pasteboardItem())
        draggingItem.setDraggingFrame(view.bounds, contents: Self.picture(of: view))
        view.beginDraggingSession(with: [draggingItem], event: event, source: self)
    }

    func draggingSession(_: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext)
        -> NSDragOperation
    {
        context == .withinApplication ? .move : []
    }

    func draggingSession(_: NSDraggingSession, endedAt _: NSPoint, operation _: NSDragOperation) {
        handler.trace.note("chip drag session ended")
        if let press {
            handler.state.end(ofPress: press) // After the drop: it has read the dragged tab by now.
        }
    }

    /// What the window shows over `view`'s area (the chip, drawn above the empty view), or `nil`.
    private static func picture(of view: NSView) -> NSImage? {
        guard let content = view.window?.contentView else { return nil }
        let rect = content.convert(view.bounds, from: view)
        guard let rep = content.bitmapImageRepForCachingDisplay(in: rect) else { return nil }
        content.cacheDisplay(in: rect, to: rep)
        let image = NSImage(size: rect.size)
        image.addRepresentation(rep)
        return image
    }
}
