import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// Driving the copy for the real-pointer pass (`DT.pointer`), built on `TermTabDriver`: the readouts (window frame,
/// file tab order, editor terminal tabs, pill order by name, sidebar frame) recorded before and after every drag, and
/// the drag itself (refused unless the person has been idle `Timing.dtPointerMinimumIdle`, then a settle).
@MainActor
struct DragPointerDriver {
    let tabs: TermTabDriver

    /// The three open files (the editor-sample fixture's top-level files), in the order they are opened.
    static let files = [FixtureContents.sampleSwiftFile, FixtureContents.readmeFile, FixtureContents.stripesFile]
    /// The two terminals' custom names, so the pill order is readable.
    static let pillNames = ["dt-one", "dt-two"]

    var context: CheckContext {
        tabs.context
    }

    func windowFrame() -> CGRect? {
        tabs.workspace.frontWindow.flatMap(TerminalAX.frame(of:))
    }

    func strip() -> AXElement? {
        tabs.workspace.frontWindow.flatMap { AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: $0) }
    }

    /// The file chips in strip order: per file, the widest element of the strip whose label names it.
    func fileChips() -> [(name: String, frame: CGRect)] {
        guard let strip = strip() else { return [] }
        var widest: [String: CGRect] = [:]
        for element in AXSearch.all(AXQuery(), under: strip) {
            guard let label = element.label, let frame = TerminalAX.frame(of: element),
                  let name = Self.files.first(where: { label.contains($0) })
            else { continue }
            if frame.width > (widest[name]?.width ?? 0) {
                widest[name] = frame
            }
        }
        return widest.map { (name: $0.key, frame: $0.value) }.sorted { $0.frame.minX < $1.frame.minX }
    }

    /// The pills in strip order, by the custom name each shows ("?" for a pill showing neither).
    func pillOrder() -> [String] {
        tabs.panelPills().map { pill in
            let texts = [pill.label, pill.help].compactMap(\.self) + TerminalAX.texts(under: pill)
            return Self.pillNames.first { name in texts.contains { $0.contains(name) } } ?? "?"
        }
    }

    /// The sidebar pane (the column split's leading pane) and its frame.
    func sidebarFrame() -> CGRect? {
        guard let window = tabs.workspace.frontWindow else { return nil }
        for split in AXSearch.all(AXQuery(role: kAXSplitGroupRole), under: window) {
            let children = split.children
            guard let splitter = children.first(where: { $0.role == kAXSplitterRole }),
                  splitter.string(kAXOrientationAttribute) == kAXVerticalOrientationValue
            else { continue }
            return children.filter { $0.role != kAXSplitterRole }
                .compactMap(TerminalAX.frame(of:))
                .min { $0.minX < $1.minX }
        }
        return nil
    }

    /// Everything a step is judged on, in one evidence line.
    func readout() -> String {
        let files = fileChips().map(\.name).joined(separator: ", ")
        return "window \(DragPointerFrames.describe(windowFrame())); files [\(files)]; "
            + "\(tabs.placement()); pills [\(pillOrder().joined(separator: ", "))]; "
            + "sidebar \(DragPointerFrames.describe(sidebarFrame()))"
    }

    /// Logs the readout under `step` and takes a screenshot of the copy's window.
    func record(_ step: String) async {
        context.log("\(step): \(readout())")
        let shot = await context.screenshot(windowTitle: tabs.workspace.frontWindow?.title)
        context.log("\(step) screenshot: \(shot.url?.lastPathComponent ?? shot.note ?? "none")")
    }

    /// One real-pointer drag (global top-left coordinates), then a settle. Returns the refusal, if any.
    func drag(from start: CGPoint, to end: CGPoint) async throws -> String? {
        let gate = context.gate
        if let refusal = gate.pointerDragRefusal(from: start, to: end, minimumIdle: Timing.dtPointerMinimumIdle) {
            return refusal
        }
        try await gate.pointerDrag(from: start, to: end, steps: Limits.pointerDragSteps)
        try await Waiter.pause(Timing.dtPointerSettle)
        return nil
    }

    /// The editor-sample project with two named terminals and the three files open, files active last.
    func setUp() async throws {
        try await tabs.terminal.openKite([FixtureContents.editorSample])
        try await tabs.terminal.newTab()
        for (index, name) in Self.pillNames.enumerated() {
            try await tabs.l2.t43.rename(index, to: name)
        }
        for file in Self.files {
            try await tabs.terminal.openFromTree(file)
        }
    }
}
