import AppKit
import ApplicationServices
import Foundation
import LiveCheckCore

/// TREEFILES: files dragged from another process (`kite-drag-source`, in Finder's place) onto the Files tree with the
/// real pointer. GitHub-hosted runner only: the drag would move a person's cursor.
///
///     dropfiles <hold ms> <path>;<path>… -> <row name | (empty) | (terminal) | (pane n) | (strip n) |
///         (window) | (editor) | (tabs)>
///         (paths under the fixtures folder; `(empty)`: below the last row; rests there <hold ms>, takes a screenshot,
///         then releases; FAIL unless the drag ended as a copy; `(editor)`, `(tabs)`: the first editor, its tab strip)
///         (`(pane n)`, `(strip n)`: the nth editor pane's content, the free end of its tab strip, `+OpenDrop`;
///         `(window)`: the middle of the focused window, for Welcome)
///     rowdrag <hold ms> <row name> -> <any target of dropfiles | (composer)> (a drag of one of the tree's own rows;
///         `(composer)`: the focused window's Chat composer, `RowDragTarget`)
///     rowdrag-straight … (the same on the straight line: without the first move to the side)
extension Audit3Steps {
    private static let emptyArea = "(empty)"
    /// Where the panel goes, from the focused window's bottom right corner.
    static let panelInset: CGFloat = 120
    static let panelSide: CGFloat = 60

    private static let terminal = "(terminal)"
    /// How far a row is dragged to the side first.
    private static let sideways: CGFloat = 200

    func requireHosted(_ verb: String) throws {
        guard ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted", gate.mode != .background
        else { throw InputGateError.needsIdle("\(verb): a real-pointer drag; hosted only") }
    }

    func dragRow(_ rest: String, straight: Bool = false) async throws {
        try requireHosted("rowdrag")
        let sides = rest.components(separatedBy: " -> ")
        let head = (sides.first ?? "").split(separator: " ", maxSplits: 1).map(String.init)
        guard sides.count == 2, head.count == 2, let hold = Int(head[0]) else {
            throw EditorCheckError.notFound("rowdrag needs `<hold ms> <row> -> <target>` (\(rest))")
        }
        let start = try dropPoint(head[1])
        let end = try dropPoint(sides[1])
        guard InputGate.windowOwner(at: start) == context.pid, InputGate.windowOwner(at: end) == context.pid else {
            throw EditorCheckError.notFound("the copy's window under \(start) and \(end)")
        }
        context.log("rowdrag \(head[1]) \(start) -> \(end)")
        // Out to the side first, as a hand does to take a row out of the list (`DragPath`).
        let side = CGPoint(x: start.x + Self.sideways, y: start.y)
        try await gate.pointerDrag(
            from: start, by: straight ? nil : side, to: end, steps: Limits.pointerDragSteps, hold: .milliseconds(hold)
        ) {
            await shot("row \(head[1]) held over \(sides[1])", window: nil)
            // The whole screen shows the dragged row's picture: a drag really is under way.
            do {
                try await shotScreen("the same, whole screen")
            } catch {
                context.log("whole-screen shot failed: \(error.localizedDescription)")
            }
        }
    }

    func dropFiles(_ rest: String, _ verdict: inout EditorVerdict) async throws {
        try requireHosted("dropfiles")
        let sides = rest.components(separatedBy: " -> ")
        let head = (sides.first ?? "").split(separator: " ", maxSplits: 1).map(String.init)
        guard sides.count == 2, head.count == 2, let hold = Int(head[0]) else {
            throw EditorCheckError.notFound("dropfiles needs `<hold ms> <path>;… -> <row>` (\(rest))")
        }
        let files = try agentFiles(head[1])
        let end = try dropPoint(sides[1])
        guard InputGate.windowOwner(at: end) == context.pid else {
            throw EditorCheckError.notFound("the copy's window under \(end)")
        }
        guard let window = focusedWindow.flatMap(EditorAX.frame) else {
            throw EditorCheckError.notFound("the focused window's frame")
        }
        let corner = CGPoint(x: window.maxX - Self.panelInset, y: window.maxY - Self.panelInset)
        let source = try startSource(at: corner, files: files)
        defer { source.process.terminate() }
        let start = CGPoint(x: corner.x + Self.panelSide / 2, y: corner.y + Self.panelSide / 2)
        try await waitForPanel(of: source.process.processIdentifier, over: start)
        context.log("dropfiles \(files.map(\.lastPathComponent)) \(start) -> \(end)")
        try await gate.pointerDrag(
            from: start, to: end, steps: Limits.pointerDragSteps, hold: .milliseconds(hold)
        ) {
            await shot("while holding over \(sides[1])", window: nil)
            context.log("tree while holding: \(treeNames().joined(separator: " | "))")
        }
        let ended = try await Waiter.until(timeout: Timing.dragSourceStart) { source.output.contains("dropped") }
        context.log("drag source: \(source.output.split(separator: "\n").joined(separator: ", "))")
        verdict.expect(
            ended && source.output.contains("dropped \(NSDragOperation.copy.rawValue)"),
            "the files were dropped on \(sides[1]) as a copy"
        )
        try await source.finish()
    }

    /// The fixture files of `list` (`a;b;…`); every one must be inside the agent folder.
    private func agentFiles(_ list: String) throws -> [URL] {
        let files = list.split(separator: ";").map { context.fixture(String($0)) }
        for file in files where !context.paths.isInsideAgentFolder(file) {
            throw HarnessError.safetyRefusal("dropfiles: \(file.path) is outside the agent folder")
        }
        return files
    }

    /// Waits until the drag source's panel is on screen over `start`, then holds still before the press.
    private func waitForPanel(of pid: pid_t, over start: CGPoint) async throws {
        // Its "ready" is too early: the panel may not be on screen yet, and the press would go to the copy under it.
        let isUp = try await Waiter.until(timeout: Timing.dragSourceStart) {
            WindowLocator.hasWindow(pid: pid, over: start)
        }
        guard isUp else { throw EditorCheckError.timedOut("the drag source's panel") }
        try await Waiter.pause(Timing.pointerDragHold)
    }

    func dropPoint(_ name: String) throws -> CGPoint {
        if let point = try openDropPoint(name) {
            return point
        }
        if name == RowDragTarget.composer {
            return try composerPoint()
        }
        if name == Self.terminal {
            guard let frame = terminalAreas().first.flatMap(EditorAX.frame) else {
                throw EditorCheckError.notFound("a terminal")
            }
            return CGPoint(x: frame.midX, y: frame.midY)
        }
        if name == "(editor)" || name == "(tabs)" {
            let window = focusedWindow ?? context.app.windows.first
            let area = name == "(editor)"
                ? editorAreas().first
                : window
                .flatMap { EditorAX.all(under: $0) { $0.role == kAXGroupRole && $0.label == "Editor tabs" }.first }
            guard let frame = area.flatMap(EditorAX.frame) else { throw EditorCheckError.notFound(name) }
            return CGPoint(x: frame.midX, y: frame.midY)
        }
        if name == Self.emptyArea {
            guard let window = focusedWindow ?? context.app.windows.first,
                  let outline = AXSearch.first(AXQuery(role: kAXOutlineRole), under: window),
                  let area = outline.element(kAXParentAttribute).flatMap(EditorAX.frame)
            else { throw EditorCheckError.notFound("the tree's area") }
            let last = treeRows().last.flatMap(EditorAX.frame)?.maxY ?? area.minY
            guard area.maxY - last > Self.panelSide else { throw EditorCheckError.notFound("room under the last row") }
            return CGPoint(x: area.midX, y: (last + area.maxY) / 2)
        }
        guard let frame = treeRow(name).flatMap(EditorAX.frame) else {
            throw EditorCheckError.notFound("the tree row \(name)")
        }
        return CGPoint(x: frame.midX, y: frame.midY)
    }

    /// The middle of the part of the focused window's Chat composer that is inside the window.
    private func composerPoint() throws -> CGPoint {
        let window = focusedWindow ?? context.app.windows.first
        let query = AXQuery(role: kAXTextAreaRole, label: ChatSendFixture.composerLabel)
        guard let frame = window.flatMap({ AXSearch.first(query, under: $0) }).flatMap(EditorAX.frame),
              let bounds = window.flatMap(EditorAX.frame),
              let point = RowDragTarget.visibleMiddle(of: frame, in: bounds)
        else { throw EditorCheckError.notFound("the Chat composer inside the window") }
        return point
    }

    func startSource(at corner: CGPoint, files: [URL]) throws -> DragSourceProcess {
        try startHelper(at: corner, files.map(\.path))
    }

    func startHelper(at corner: CGPoint, _ rest: [String]) throws -> DragSourceProcess {
        guard let folder = Bundle.main.executableURL?.resolvingSymlinksInPath().deletingLastPathComponent() else {
            throw EditorCheckError.notFound("the harness's folder")
        }
        return try DragSourceProcess(
            executable: folder.appending(path: "kite-drag-source"),
            arguments: ["\(Int(corner.x))", "\(Int(corner.y))"] + rest
        )
    }
}
