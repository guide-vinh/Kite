import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// Driving the copy for the SPLIT checks (`SP.*`), built on `EditorDriver`: the editor-sample project with Sample.swift
/// and README.md open, the tab bands ("Editor tabs" groups) and their chips read by Accessibility, the split keys
/// (menu keys, or the command channel's background routes in `--mode background`), and the real-pointer drag.
@MainActor
struct SplitDriver {
    let editor: EditorDriver

    static let project = FixtureContents.editorSample
    /// The two open files, in opening order: the second is active after the setup.
    static let files = [FixtureContents.sampleSwiftFile, FixtureContents.readmeFile]
    static let left = files[0]
    static let right = files[1]

    static let split = KeyStroke(.backslash, [.command])
    static let focusLeft = KeyStroke(.leftArrow, [.control, .command])
    static let focusRight = KeyStroke(.rightArrow, [.control, .command])

    var context: CheckContext {
        editor.context
    }

    // MARK: Reading

    /// The tab bands of the project window, left to right.
    func bands() -> [AXElement] {
        guard let window = editor.projectWindow(Self.project) else { return [] }
        return AXSearch.all(AXQuery(label: V1Labels.editorTabs), under: window)
            .compactMap { band in EditorAX.frame(band).map { (band, $0) } }
            .sorted { $0.1.minX < $1.1.minX }
            .map(\.0)
    }

    /// The chips of `band` naming one of `files`, left to right: per file the widest element whose label names it.
    func chips(in band: AXElement) -> [(name: String, frame: CGRect)] {
        var widest: [String: CGRect] = [:]
        for element in AXSearch.all(AXQuery(), under: band) {
            guard let label = element.label, let frame = EditorAX.frame(element),
                  let name = Self.files.first(where: { label.contains($0) })
            else { continue }
            if frame.width > (widest[name]?.width ?? 0) {
                widest[name] = frame
            }
        }
        return widest.map { (name: $0.key, frame: $0.value) }.sorted { $0.frame.minX < $1.frame.minX }
    }

    /// The file names per band, left to right.
    func panes() -> [[String]] {
        bands().map { chips(in: $0).map(\.name) }
    }

    func isSplit() -> Bool {
        SplitPanes.isSplit(panes(), left: Self.left, right: Self.right)
    }

    func isJoined() -> Bool {
        SplitPanes.isJoined(panes(), files: Self.files)
    }

    /// Whether the window title names `file` (the focused pane's active tab).
    func titleNames(_ file: String) -> Bool {
        editor.windowTitle(Self.project) == EditorLabels.windowTitle(file: file, project: Self.project)
    }

    /// Everything a step is judged on, in one evidence line.
    func readout() -> String {
        let frames = bands().compactMap(EditorAX.frame).map(EditorGeometry.describe).joined(separator: ", ")
        return "bands \(SplitPanes.describe(panes())) at [\(frames)]; title \"\(editor.windowTitle(Self.project))\""
    }

    /// Waits up to `Timing.splitPaneWait` for `condition`.
    func wait(_ condition: @escaping @MainActor () -> Bool) async throws -> Bool {
        try await Waiter.until(timeout: Timing.splitPaneWait) { condition() }
    }

    /// Logs the readout under `step` and captures the copy's window.
    func record(_ step: String) async {
        try? await Waiter.pause(EditorTiming.drawSettle) // try?: a cancelled settle only shortens the wait.
        context.log("\(step): \(readout())")
        let shot = await context.screenshot(windowTitle: editor.projectWindow(Self.project)?.title)
        context.log("\(step) screenshot: \(shot.url?.lastPathComponent ?? "none") \(shot.note ?? "")")
    }

    // MARK: Acting

    /// One split key: posted to the copy (classic), or its background route through the command channel.
    func send(_ stroke: KeyStroke) async throws {
        context.log("key \(stroke)")
        try await editor.gate.send(stroke)
    }

    /// The project open, unsplit, Sample.swift then README.md opened from the tree. Returns what is missing, or `nil`.
    func setUp() async throws -> String? {
        try await join()
        for file in Self.files {
            try await editor.openFile(file, in: Self.project)
        }
        guard try await wait({ isJoined() && titleNames(Self.right) }) else {
            return "one band with \(Self.files.joined(separator: " and ")), \(Self.right) active"
        }
        return nil
    }

    /// Joins the panes if split: the right pane takes the keyboard (⌃⌘→ unless the title already names its file),
    /// then ⌘\ sends its one tab left.
    func join() async throws {
        guard bands().count > 1 else { return }
        context.log("split at the start: joining (\(readout()))")
        let rightFiles = panes().last ?? []
        if !rightFiles.contains(where: titleNames) {
            try await send(Self.focusRight)
            _ = try await wait { rightFiles.contains(where: titleNames) }
        }
        try await send(Self.split)
        guard try await wait({ bands().count == 1 }) else {
            throw EditorCheckError.timedOut("joining the panes: \(readout())")
        }
    }

    /// One real-pointer drag (global top-left coordinates), refused unless the person has been idle
    /// `Timing.dtPointerMinimumIdle`, then a settle (`Timing.dtPointerSettle`). Returns the refusal, if any.
    func drag(
        from start: CGPoint, to end: CGPoint, hover: Duration = Timing.pointerDragHold,
        whileHovering: (@MainActor () async -> Void)? = nil
    ) async throws -> String? {
        let gate = editor.gate
        if let refusal = gate.pointerDragRefusal(from: start, to: end, minimumIdle: Timing.dtPointerMinimumIdle) {
            return refusal
        }
        context.log("drag \(start) → \(end)")
        try await gate.pointerDrag(
            from: start, to: end, steps: Limits.pointerDragSteps, hold: hover, whileHolding: whileHovering
        )
        try await Waiter.pause(Timing.dtPointerSettle)
        return nil
    }

    /// The bottom of the editor's content (the text area's scroll view), else of the project window.
    func contentBottom() -> CGFloat? {
        if let text = editor.editor(in: Self.project),
           let scroll = editor.ancestor(of: text, role: EditorAX.scrollAreaRole) ?? Optional(text),
           let frame = EditorAX.frame(scroll)
        {
            return frame.maxY
        }
        return editor.projectWindow(Self.project).flatMap(EditorAX.frame)?.maxY
    }
}
