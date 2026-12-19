import AppKit
import ApplicationServices
import Foundation
import LiveCheckCore

/// DROPOPEN: where a file is dropped to open it, and the Files tree's other pointer actions. GitHub-hosted runner only.
///
///     rowout <row name> (a tree row dragged to another app, `kite-drag-source --receive`; FAIL unless that app got the
///         row's file URL, with the copy operation offered)
///     rowout-straight <row name> (the same on the straight line from the row, diagonally down: no move to the side)
///     doubleclick <row name> | treewheel <lines> (FAIL unless the tree's rows moved by the wheel)
///     textdrag <word> -> <word> (the first editor text area: double clicks the first word, then drags that selection
///         to the start of the second)
extension Audit3Steps {
    /// How far under its strip a pane is hit: below the path bar or the diff header, above the terminal panel.
    private static let paneDepth: CGFloat = 150
    /// How far behind the last tab a strip is hit.
    private static let stripGap: CGFloat = 24
    /// How far inside the window the right edge zone is hit.
    private static let edgeInset: CGFloat = 70
    private static let wheelSettle: Duration = .milliseconds(700)

    /// `(pane n)`, `(strip n)`, `(window)`; `nil` for any other name.
    func openDropPoint(_ name: String) throws -> CGPoint? {
        guard let window = focusedWindow ?? context.app.windows.first else { return nil }
        if name == "(window)" {
            return EditorAX.frame(window).map { CGPoint(x: $0.midX, y: $0.midY) }
        }
        let parts = name.trimmingCharacters(in: CharacterSet(charactersIn: "()")).split(separator: " ")
        guard name.hasPrefix("("), parts.count == 2, ["pane", "strip"].contains(parts[0]), let number = Int(parts[1])
        else { return nil }
        let strips = EditorAX.all(under: window) {
            $0.role == kAXGroupRole && $0.label.map(V1Labels.editorTabsAnyLanguage.contains) == true
        }
        guard strips.indices.contains(number - 1), let strip = EditorAX.frame(strips[number - 1]) else {
            throw EditorCheckError.notFound("editor strip \(number) of \(strips.count)")
        }
        if parts[0] == "pane" {
            return CGPoint(x: strip.midX, y: strip.maxY + Self.paneDepth)
        }
        let areas = strips[number - 1].children.filter { $0.role == EditorAX.scrollAreaRole }
        let tabs = areas.flatMap { EditorAX.all(under: $0) { $0.role == kAXButtonRole } }
        let last = tabs.compactMap(EditorAX.frame).map(\.maxX).max()
        return CGPoint(x: last.map { min($0 + Self.stripGap, strip.maxX - 1) } ?? strip.midX, y: strip.midY)
    }

    /// The drop zone at the right edge of the first pane's content.
    func editorEdge() throws -> CGRect? {
        guard let middle = try openDropPoint("(pane 1)"), let strip = try openDropPoint("(strip 1)") else { return nil }
        let window = (focusedWindow ?? context.app.windows.first).flatMap(EditorAX.frame)
        return window
            .map { CGRect(x: $0.maxX - Self.edgeInset, y: strip.y, width: 0, height: (middle.y - strip.y) * 4) }
    }

    /// `straight`: on the straight line from the row to the receiver (diagonally down), without the move to the side.
    func dragRowOut(_ name: String, straight: Bool = false, _ verdict: inout EditorVerdict) async throws {
        try requireHosted("rowout")
        let start = try dropPoint(name)
        guard let window = focusedWindow.flatMap(EditorAX.frame) else {
            throw EditorCheckError.notFound("the focused window's frame")
        }
        let corner = CGPoint(x: window.maxX - Self.panelInset, y: window.maxY - Self.panelInset)
        let receiver = try startHelper(at: corner, ["--receive"])
        defer { receiver.process.terminate() }
        let end = CGPoint(x: corner.x + Self.panelSide / 2, y: corner.y + Self.panelSide / 2)
        let isUp = try await Waiter.until(timeout: Timing.dragSourceStart) {
            WindowLocator.hasWindow(pid: receiver.process.processIdentifier, over: end)
        }
        guard isUp else { throw EditorCheckError.timedOut("the receiver's panel") }
        try await Waiter.pause(Timing.pointerDragHold)
        let side = CGPoint(x: end.x, y: start.y)
        try await gate.pointerDrag(from: start, by: straight ? nil : side, to: end, steps: Limits.pointerDragSteps)
        _ = try await Waiter.until(timeout: Timing.dragSourceStart) { receiver.output.contains("received") }
        context.log("receiver: \(receiver.output.split(separator: "\n").joined(separator: ", "))")
        let words = receiver.output.split(separator: "\n").first { $0.hasPrefix("received") }?
            .split(separator: " ", maxSplits: 2).map(String.init) ?? []
        let offered = NSDragOperation(rawValue: words.count == 3 ? UInt(words[1]) ?? 0 : 0)
        verdict.expect(
            offered.contains(.copy) && words.last?.hasSuffix("/\(name)") == true,
            "another app got \(name) as a file it may copy (got: \(words))"
        )
        try await receiver.finish()
    }

    func doubleClickRow(_ name: String) async throws {
        try requireHosted("doubleclick")
        try await doubleClick(at: dropPoint(name))
    }

    private func doubleClick(at point: CGPoint) async throws {
        guard InputGate.windowOwner(at: point) == context.pid else {
            throw EditorCheckError.notFound("the copy's window under \(point)")
        }
        try gate.checkFocus()
        try gate.postDragPointer(.mouseMoved, at: point, from: point)
        try await Waiter.pause(Timing.pointerDragHold)
        for click in 1 ... 2 {
            for type in [CGEventType.leftMouseDown, .leftMouseUp] {
                try gate.postDragPointer(type, at: point, from: point, clickCount: click)
                try await Waiter.pause(Timing.dragEventGap)
            }
        }
    }

    /// A wheel turn over the middle of the tree, at the HID tap: it goes to what is under the cursor.
    func wheelOverTree(_ rest: String, _ verdict: inout EditorVerdict) async throws {
        try requireHosted("treewheel")
        guard let lines = Int32(rest), let outline = treeRows().first?.element(kAXParentAttribute),
              let area = outline.element(kAXParentAttribute).flatMap(EditorAX.frame),
              let before = treeRows().first.flatMap(EditorAX.frame)?.minY
        else { throw EditorCheckError.notFound("treewheel needs a number of lines and a tree with rows") }
        let point = CGPoint(x: area.midX, y: area.midY)
        guard InputGate.windowOwner(at: point) == context.pid else {
            throw EditorCheckError.notFound("the copy's window under \(point)")
        }
        try gate.checkFocus()
        try gate.postDragPointer(.mouseMoved, at: point, from: point)
        try await Waiter.pause(Timing.pointerDragHold)
        guard let event = CGEvent(
            scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: lines, wheel2: 0, wheel3: 0
        ) else { throw InputGateError.eventCreationFailed("wheel") }
        try gate.postHosted(event)
        try await Waiter.pause(Self.wheelSettle)
        let moved = (treeRows().first.flatMap(EditorAX.frame)?.minY ?? before) - before
        verdict.expect(lines < 0 ? moved < 0 : moved > 0, "the wheel (\(lines)) scrolls the tree (moved \(moved) pt)")
    }

    func dragText(_ rest: String) async throws {
        try requireHosted("textdrag")
        let words = rest.components(separatedBy: " -> ")
        guard words.count == 2, let window = focusedWindow,
              let area = EditorAX.all(under: window, {
                  $0.role == kAXTextAreaRole && $0.label == "Editor"
              }).first, let text = area.valueText as NSString?
        else { throw EditorCheckError.notFound("textdrag needs `<word> -> <word>` and an editor") }
        let ranges = words.map { text.range(of: $0) }
        guard ranges.allSatisfy({ $0.location != NSNotFound }),
              let from = Self.bounds(of: area, location: ranges[0].location, length: ranges[0].length),
              let to = Self.bounds(of: area, location: ranges[1].location, length: ranges[1].length)
        else { throw EditorCheckError.notFound("\(words) in the editor") }
        let start = CGPoint(x: from.midX, y: from.midY)
        try await doubleClick(at: start)
        try await Waiter.pause(Self.wheelSettle) // Past the double click time: the next press is a press of its own.
        context.log("textdrag \(start) -> \(to), selected: \(area.string(kAXSelectedTextAttribute) ?? "nothing")")
        try await gate.pointerDrag(
            from: start, to: CGPoint(x: to.minX + 1, y: to.midY), steps: Limits.pointerDragSteps
        ) {
            await shot("text held over \(words[1])", window: nil)
        }
    }
}
