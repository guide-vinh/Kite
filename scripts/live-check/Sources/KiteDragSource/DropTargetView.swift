import AppKit

/// The panel's view with `--receive`: another app that takes files; it prints what each drop offered (`main.swift`).
final class DropTargetView: NSView {
    override func draw(_: NSRect) {
        NSColor.systemTeal.setFill()
        bounds.fill()
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        sender.draggingSourceOperationMask.intersection(.copy)
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let board = sender.draggingPasteboard
        let files = board
            .readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        for file in files {
            say("received \(sender.draggingSourceOperationMask.rawValue) \(file.path)")
        }
        return !files.isEmpty
    }
}
