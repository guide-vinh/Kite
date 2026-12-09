// DRAGCRASH, GitHub-hosted runner only. bench receive <x> <y> <out file> | bench drive <pid> <drags> <modes> <rows file>
// drive drags rows t10.txt... of the app's Files tree to the receiver with the real pointer and prints one line per drag.
// modes (comma separated): calibrate (read the rows' places by AX, save them, no drags), ax (set AXEnhancedUserInterface, as
// the live-check harness does), walk (read the whole AX tree before and after each drag), rkill (a new receiver for each
// drag, ended right after the drop, or with rlate 2 s later), warp (the cursor jumps back after each drag). None: what a person's Mac does.
import AppKit
import ApplicationServices
setvbuf(stdout, nil, _IOLBF, 0)
guard ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted" else { print("hosted runner only"); exit(3) }
let arguments = CommandLine.arguments
let side: CGFloat = 60

final class DropView: NSView {
    var out = ""
    override func draw(_: NSRect) { NSColor.systemTeal.setFill(); bounds.fill() }
    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation { sender.draggingSourceOperationMask.intersection(.copy) }
    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let files = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        for file in files { append("received \(file.lastPathComponent)\n", out) }
        return !files.isEmpty
    }
}
func append(_ text: String, _ path: String) {
    guard let handle = FileHandle(forWritingAtPath: path) else { FileManager.default.createFile(atPath: path, contents: Data(text.utf8)); return }
    handle.seekToEndOfFile(); handle.write(Data(text.utf8)); handle.closeFile()
}
func lines(_ path: String) -> [String] {
    ((try? String(contentsOfFile: path, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
}
func receive() {
    let x = Double(arguments[2])!, y = Double(arguments[3])!
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let height = NSScreen.screens[0].frame.height
    let panel = NSPanel(contentRect: NSRect(x: x, y: height - y - side, width: side, height: side),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    let view = DropView(frame: NSRect(x: 0, y: 0, width: side, height: side))
    view.out = arguments[4]
    view.registerForDraggedTypes([.fileURL])
    panel.contentView = view
    panel.level = .floating
    panel.hidesOnDeactivate = false
    panel.orderFrontRegardless()
    app.run()
}

func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}
func frame(_ element: AXUIElement) -> CGRect? {
    guard let p = attribute(element, kAXPositionAttribute), let s = attribute(element, kAXSizeAttribute) else { return nil }
    var point = CGPoint.zero, size = CGSize.zero
    AXValueGetValue(p as! AXValue, .cgPoint, &point); AXValueGetValue(s as! AXValue, .cgSize, &size)
    return CGRect(origin: point, size: size)
}
/// The whole tree; calls `visit` with each element's texts.
func walk(_ element: AXUIElement, _ depth: Int = 0, _ count: inout Int, _ visit: (AXUIElement, [String]) -> Void) {
    guard depth < 60, count < 6000 else { return }
    count += 1
    let texts = [kAXValueAttribute, kAXTitleAttribute, kAXDescriptionAttribute].compactMap { attribute(element, $0) as? String }
    _ = attribute(element, kAXRoleAttribute)
    visit(element, texts)
    for child in attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] { walk(child, depth + 1, &count, visit) }
}
func windowFrame(_ pid: pid_t) -> CGRect? {
    let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    for window in all where window[kCGWindowOwnerPID as String] as? pid_t == pid && window[kCGWindowLayer as String] as? Int == 0 {
        if let bounds = window[kCGWindowBounds as String] as? NSDictionary, let rect = CGRect(dictionaryRepresentation: bounds), rect.width > 500 { return rect }
    }
    return nil
}
func alive(_ pid: pid_t) -> Bool { kill(pid, 0) == 0 }
func ms(_ n: Int) { usleep(UInt32(n) * 1000) }
func post(_ type: CGEventType, _ point: CGPoint, _ last: CGPoint) {
    let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
    event?.setIntegerValueField(.mouseEventDeltaX, value: Int64(point.x - last.x))
    event?.setIntegerValueField(.mouseEventDeltaY, value: Int64(point.y - last.y))
    if type != .mouseMoved { event?.setIntegerValueField(.mouseEventClickState, value: 1) }
    event?.post(tap: .cghidEventTap)
}
func rowFrames(_ app: AXUIElement) -> [String: CGRect] {
    var found: [String: CGRect] = [:], count = 0
    walk(app, 0, &count) { element, texts in
        for text in texts where text.range(of: "^t[0-9][0-9]\\.txt$", options: .regularExpression) != nil && found[text] == nil { found[text] = frame(element) }
    }
    print("ax tree: \(count) elements, \(found.count) rows")
    return found
}

func drive() {
    let pid = pid_t(arguments[2])!, drags = Int(arguments[3])!, modes = Set(arguments[4].split(separator: ",").map(String.init)), rowsFile = arguments[5]
    let app = AXUIElementCreateApplication(pid)
    guard let window = windowFrame(pid) else { print("NO WINDOW"); exit(4) }
    print("window \(window) front \(NSWorkspace.shared.frontmostApplication?.processIdentifier == pid)")
    if modes.contains("ax") || modes.contains("calibrate") {
        AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue); ms(1500)
    }
    if modes.contains("calibrate") {
        for _ in 0 ..< 10 {
            let rows = rowFrames(app)
            if rows.count >= 8 {
                let text = rows.sorted { $0.key < $1.key }.map { "\($0.key) \(Int($0.value.midX - window.minX)) \(Int($0.value.midY - window.minY))" }
                try! (text.joined(separator: "\n") + "\n").write(toFile: rowsFile, atomically: true, encoding: .utf8)
                exit(0)
            }
            ms(1000)
        }
        print("NO ROWS"); exit(4)
    }
    let places = lines(rowsFile).map { $0.split(separator: " ") }.map { (String($0[0]), CGPoint(x: window.minX + Double($0[1])!, y: window.minY + Double($0[2])!)) }
    let corner = CGPoint(x: window.maxX - 120, y: window.maxY - 120), end = CGPoint(x: corner.x + side / 2, y: corner.y + side / 2)
    let out = NSTemporaryDirectory() + "received-\(pid).txt"
    func start() -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: arguments[0])
        process.arguments = ["receive", "\(corner.x)", "\(corner.y)", out]
        try! process.run(); ms(1500)
        return process
    }
    var receiver: Process? = modes.contains("rkill") ? nil : start()
    var received = 0
    func done(_ text: String) -> Never { receiver?.terminate(); print("RESULT \(text) received \(received)"); exit(0) }
    for index in 0 ..< drags {
        let (name, from) = places[index % min(places.count, 10)]
        if modes.contains("walk") { _ = rowFrames(app) }
        if modes.contains("rkill") { receiver = start() }
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
        let home = CGPoint(x: 5, y: 400), turn = CGPoint(x: end.x, y: from.y), before = lines(out).count
        post(.mouseMoved, from, from); ms(300)
        post(.leftMouseDown, from, from); ms(300)
        var last = from
        for (a, b) in [(from, turn), (turn, end)] {
            for step in 1 ... 30 {
                let part = CGFloat(step) / 30, point = CGPoint(x: a.x + (b.x - a.x) * part, y: a.y + (b.y - a.y) * part)
                post(.leftMouseDragged, point, last); last = point; ms(15)
            }
        }
        ms(300); post(.leftMouseUp, end, end)
        if modes.contains("warp") { ms(15); CGWarpMouseCursorPosition(home) }
        for _ in 0 ..< 30 where lines(out).count == before { ms(100) }
        let got = lines(out).dropFirst(before).joined(separator: ",")
        if modes.contains("rlate") { ms(2000) }
        if modes.contains("rkill") { receiver?.terminate(); receiver = nil }
        if !got.isEmpty { received += 1 }
        ms(700)
        print("drag \(index + 1) \(name) \(got.isEmpty ? "NOT RECEIVED" : got) front \(front) alive \(alive(pid))")
        if alive(pid), modes.contains("walk") { _ = rowFrames(app) }
        ms(1500)
        if !alive(pid) { done("DIED after drag \(index + 1)") }
    }
    ms(4000)
    done(alive(pid) ? "ALIVE" : "DIED after the last drag")
}
switch arguments.dropFirst().first {
case "receive": receive()
case "drive": drive()
default: exit(64)
}
