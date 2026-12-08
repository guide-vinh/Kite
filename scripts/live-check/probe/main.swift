// Hosted runner only. source: a plain SwiftUI list whose rows drag a file URL. receiver: takes it as a copy. driver: the pointer.
import AppKit
import SwiftUI
setvbuf(stdout, nil, _IOLBF, 0)
guard ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted" else { print("hosted runner only"); exit(3) }
let arguments = CommandLine.arguments
let rowNames = (10 ..< 30).map { "t\($0).txt" }

struct Rows: View {
    let folder: URL
    @State private var selection: String?
    var body: some View {
        List(selection: $selection) {
            ForEach(rowNames, id: \.self) { name in
                HStack { Text(name); Spacer() }.frame(height: 24).contentShape(Rectangle()).tag(name)
                    .onDrag { NSItemProvider(object: folder.appendingPathComponent(name) as NSURL) }
            }
        }.listStyle(.sidebar)
    }
}

final class Receiver: NSView {
    var count = 0
    override func draggingEntered(_: any NSDraggingInfo) -> NSDragOperation { .copy }
    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        count += 1
        let url = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self])?.first as? URL
        print("drop \(count) \(url?.lastPathComponent ?? "nothing")")
        return true
    }
}

func show(_ view: NSView, x: CGFloat, title: String) -> Never {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let window = NSWindow(contentRect: NSRect(x: x, y: 120, width: 400, height: 560), styleMask: [.titled],
                          backing: .buffered, defer: false)
    window.title = title
    window.contentView = view
    window.makeKeyAndOrderFront(nil)
    app.activate()
    app.run()
    exit(0)
}

func post(_ type: CGEventType, _ point: CGPoint) {
    CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?.post(tap: .cghidEventTap)
    usleep(12000)
}

switch arguments.dropFirst().first {
case "source": show(NSHostingView(rootView: Rows(folder: URL(fileURLWithPath: arguments[2]))), x: 60, title: "source")
case "receiver":
    let view = Receiver()
    view.registerForDraggedTypes([.fileURL])
    show(view, x: 540, title: "receiver")
case "driver":
    let source = pid_t(arguments[2])!, drags = Int(arguments[3])!
    let height = CGDisplayBounds(CGMainDisplayID()).height
    for index in 0 ..< drags {
        // Window content spans y 120...680 from the bottom; the rows start a little below its top edge.
        let start = CGPoint(x: 200, y: height - 680 + 60 + CGFloat(index % 12) * 28)
        let end = CGPoint(x: 740, y: height - 400)
        // As Kite's check: the source is the active app, and the pointer goes sideways all the way, then down.
        let title = CGPoint(x: 300, y: height - 680 - 16), corner = CGPoint(x: end.x, y: start.y)
        post(.mouseMoved, title); post(.leftMouseDown, title); usleep(60_000); post(.leftMouseUp, title); usleep(700_000)
        post(.mouseMoved, start); usleep(150_000)
        post(.leftMouseDown, start); usleep(120_000)
        for (from, to) in [(start, corner), (corner, end)] {
            for step in 1 ... 25 {
                let part = CGFloat(step) / 25
                post(.leftMouseDragged, CGPoint(x: from.x + (to.x - from.x) * part, y: from.y + (to.y - from.y) * part))
            }
        }
        usleep(300_000); post(.leftMouseUp, end); usleep(1_500_000)
        if kill(source, 0) != 0 { print("SOURCE DIED after drag \(index + 1)"); exit(1) }
    }
    print("source alive after \(drags) drags")
default: exit(64)
}
