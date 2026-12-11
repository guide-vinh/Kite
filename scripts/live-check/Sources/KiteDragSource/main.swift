import AppKit

// TREEFILES: stands in for Finder in a live check. `kite-drag-source <x> <y> <file>...` shows a small panel with its
// top-left corner at (x, y) (global top-left coordinates); a mouse drag that starts on it carries the files, as a
// Finder
// drag does (copy, move, link and generic offered outside). The panel never activates this process, so the app under
// test stays frontmost. `kite-drag-source <x> <y> --receive` shows the same panel as a drop target instead (another app
// that takes files); it prints "received <offered operations> <URL>" for each file. It prints "ready", then "dropped
// <operation>" after each drag, and ends after its time limit.

/// The panel's size; the harness starts its drag at the centre.
let panelSide: CGFloat = 60
/// The longest one drag step may take before the helper ends on its own.
let lifeLimit: TimeInterval = 60

func say(_ line: String) {
    FileHandle.standardOutput.write(Data("\(line)\n".utf8))
}

final class DragSourceView: NSView, NSDraggingSource {
    var files: [URL] = []

    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with _: NSEvent) {}

    override func mouseDragged(with event: NSEvent) {
        let items = files.map { file in
            let item = NSDraggingItem(pasteboardWriter: file as NSURL)
            item.setDraggingFrame(bounds.insetBy(dx: 14, dy: 14), contents: NSWorkspace.shared.icon(forFile: file.path))
            return item
        }
        beginDraggingSession(with: items, event: event, source: self)
    }

    override func draw(_: NSRect) {
        NSColor.systemOrange.setFill()
        bounds.fill()
    }

    func draggingSession(_: NSDraggingSession, sourceOperationMaskFor _: NSDraggingContext) -> NSDragOperation {
        [.copy, .move, .link, .generic]
    }

    func draggingSession(_: NSDraggingSession, endedAt _: NSPoint, operation: NSDragOperation) {
        say("dropped \(operation.rawValue)")
    }
}

final class DropTargetView: NSView {
    override func draw(_: NSRect) {
        NSColor.systemTeal.setFill()
        bounds.fill()
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        sender.draggingSourceOperationMask.intersection(.copy)
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        let files = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
        for file in files {
            say("received \(sender.draggingSourceOperationMask.rawValue) \(file.path)")
        }
        return !files.isEmpty
    }
}

let arguments = CommandLine.arguments
guard arguments.count > 3, let left = Double(arguments[1]), let top = Double(arguments[2]) else {
    FileHandle.standardError.write(Data("usage: kite-drag-source <x> <y> <file>...\n".utf8))
    exit(3)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let mainHeight = NSScreen.screens.first?.frame.height ?? 0
let panel = NSPanel(
    contentRect: NSRect(x: left, y: mainHeight - top - panelSide, width: panelSide, height: panelSide),
    styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
)
let area = NSRect(x: 0, y: 0, width: panelSide, height: panelSide)
if arguments[3] == "--receive" {
    let target = DropTargetView(frame: area)
    target.registerForDraggedTypes([.fileURL])
    panel.contentView = target
} else {
    let source = DragSourceView(frame: area)
    source.files = arguments.dropFirst(3).map { URL(fileURLWithPath: $0) }
    panel.contentView = source
}

panel.level = .floating
panel.hidesOnDeactivate = false
panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary] // Also over the app under test in full screen.
panel.orderFrontRegardless()
DispatchQueue.main.async {
    say("ready")
}

DispatchQueue.main.asyncAfter(deadline: .now() + lifeLimit) {
    exit(0)
}

app.run()
