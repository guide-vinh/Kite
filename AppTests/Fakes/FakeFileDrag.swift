import AppKit

/// A drag of files over a window, for a view's drag-destination methods: nothing is dragged on screen. `source` is
/// `nil` for a drag from another app, such as Finder. Not main-actor isolated: AppKit's protocol is not.
final class FakeFileDrag: NSObject, NSDraggingInfo {
    let draggingPasteboard: NSPasteboard
    let draggingSource: Any?
    let draggingSourceOperationMask: NSDragOperation
    var draggingLocation: NSPoint
    var draggingFormation: NSDraggingFormation = .default
    var animatesToDestination = false
    var numberOfValidItemsForDrop = 1
    let draggingDestinationWindow: NSWindow? = nil
    let draggedImageLocation = NSPoint.zero
    let draggedImage: NSImage? = nil
    let draggingSequenceNumber = 1
    let springLoadingHighlight = NSSpringLoadingHighlight.none

    /// - Parameter location: in window coordinates.
    @MainActor
    init(_ urls: [URL], at location: NSPoint, source: Any? = nil, operations: NSDragOperation = [.copy, .move]) {
        draggingPasteboard = NSPasteboard(name: NSPasteboard.Name("kite.test.drag.\(UUID().uuidString)"))
        draggingPasteboard.clearContents()
        draggingPasteboard.writeObjects(urls.map { $0 as NSURL })
        draggingSource = source
        draggingSourceOperationMask = operations
        draggingLocation = location
    }

    @MainActor
    func release() {
        draggingPasteboard.releaseGlobally()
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
