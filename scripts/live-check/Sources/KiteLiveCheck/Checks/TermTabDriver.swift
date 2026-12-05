import ApplicationServices
import Foundation
import LiveCheckCore

/// Driving the copy for the TERMTAB checks (`TT.*`), built on `L2TermDriver` → `T43Driver` → `TerminalDriver` →
/// `V1Workspace`: where the terminals are (editor tabs with the "Show Terminals in Panel" action in the editor strip,
/// pills in the panel), ⌃⌘T (posted to the copy's PID through `InputGate`, the keyboard in the acting terminal), the
/// shell's PID from its printed line, and whether that PID still descends from the copy.
@MainActor
struct TermTabDriver {
    let l2: L2TermDriver

    init(context: CheckContext) {
        l2 = L2TermDriver(context: context)
    }

    var context: CheckContext {
        l2.context
    }

    var terminal: TerminalDriver {
        l2.terminal
    }

    var workspace: V1Workspace {
        l2.workspace
    }

    /// Terminal tabs in the editor area's strip: elements of the "Editor tabs" group with the move-back action.
    func editorTerminalTabs() -> [AXElement] {
        guard let window = workspace.frontWindow,
              let strip = AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: window)
        else { return [] }
        return AXSearch.all(AXQuery(), under: strip).filter { element in
            element.actionNames.contains { V1ActionName.matches($0, TermTabLabels.moveToPanelAction) }
        }
    }

    /// The button labelled `label` in the editor strip (`inEditorStrip`) or anywhere in the window; `nil` when none.
    func button(_ label: String, inEditorStrip: Bool = false) -> AXElement? {
        guard let window = workspace.frontWindow else { return nil }
        let scope = inEditorStrip ? AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: window) : window
        return scope.flatMap { AXSearch.first(AXQuery(role: kAXButtonRole, label: label), under: $0) }
    }

    /// The editor strip's "»" overflow menu (audit 0.1.10 D2); `nil` while the chips fit.
    func editorOverflowButton() -> AXElement? {
        guard let window = workspace.frontWindow,
              let strip = AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: window)
        else { return nil }
        return AXSearch.first(AXQuery(identifier: TermTabLabels.editorOverflowID), under: strip)
    }

    /// Whether the active terminal chip lies within the strip's view: from the strip's leading edge to the "»" menu
    /// (the scroll view's end); `nil` when no chip is active or a frame is unreadable.
    func activeEditorChipShown() -> Bool? {
        guard let window = workspace.frontWindow,
              let strip = AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: window),
              let chip = editorTerminalTabs().first(where: { $0.bool(kAXSelectedAttribute) == true }),
              let chipFrame = TerminalAX.frame(of: chip), let stripFrame = TerminalAX.frame(of: strip)
        else { return nil }
        let end = editorOverflowButton().flatMap(TerminalAX.frame(of:))?.minX ?? stripFrame.maxX
        return chipFrame.minX >= stripFrame.minX - 1 && chipFrame.maxX <= end + 1
    }

    /// Presses the button labelled `label` (AXPress, no pointer); `false` when it is not there.
    func pressButton(_ label: String, inEditorStrip: Bool = false) throws -> Bool {
        guard let element = button(label, inEditorStrip: inEditorStrip) else { return false }
        try context.gate.press(element)
        return true
    }

    /// The panel's pills (`TerminalDriver.pills`: "Close Tab" buttons outside the editor strip).
    func panelPills() -> [AXElement] {
        workspace.frontWindow.map { terminal.pills(in: $0) } ?? []
    }

    /// "2 in the editor area, 1 in the panel" for verdicts.
    func placement() -> String {
        "\(editorTerminalTabs().count) in the editor area, \(panelPills().count) in the panel"
    }

    /// Waits until `top` terminals are in the editor strip and `panel` pills in the panel.
    func waitForPlacement(top: Int, panel: Int, timeout: Duration = Timing.termTabMoveWait) async throws -> Bool {
        try await Waiter.until(timeout: timeout) {
            editorTerminalTabs().count == top && panelPills().count == panel
        }
    }

    /// Whether the Files sidebar shows (its fixture file row is in the window): hidden while a pane is maximized. A
    /// README.md editor tab left open by an earlier check is not the sidebar (TT.fsrestore, hosted run 47501737372):
    /// matches inside the editor strip's frame do not count.
    func showsSidebar() -> Bool {
        guard let window = workspace.frontWindow else { return false }
        let name = TermTabLabels.sidebarFileName
        let strip = AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: window).flatMap(TerminalAX.frame(of:))
        return [AXQuery(title: name), AXQuery(label: name), AXQuery(value: name)].contains { query in
            AXSearch.all(query, under: window).contains { match in
                guard let strip, let frame = TerminalAX.frame(of: match) else { return true }
                return !strip.contains(CGPoint(x: frame.midX, y: frame.midY))
            }
        }
    }

    /// Waits until the editor area shows no empty state ("No file open"): with only terminal tabs in its strip, it
    /// then shows the active terminal. Called once the strip holds its tabs; a draw settle first, so an empty state
    /// that is about to be drawn is not missed.
    func waitForEditorAreaContent(timeout: Duration = Timing.termTabMoveWait) async throws -> Bool {
        try await Waiter.pause(EditorTiming.drawSettle)
        return try await Waiter.until(timeout: timeout) {
            guard let window = workspace.frontWindow else { return false }
            let title = TermTabLabels.editorEmptyTitle
            return AXSearch.first(AXQuery(value: title), under: window) == nil
                && AXSearch.first(AXQuery(label: title), under: window) == nil
        }
    }

    /// ⌃⌘T with the keyboard in the shown terminal: Show Terminals as Tabs / in Panel (every terminal moves).
    func pressMove() async throws {
        try await workspace.focusTerminal()
        try await context.gate.send(KeyStroke(.t, [.control, .command]))
    }

    /// Prints the shell's PID and returns the last one printed (`nil` when none shows in time).
    func shellPID() async throws -> Int32? {
        let before = TermTabReading.pids(in: workspace.terminalText).count
        try await workspace.run(TermTabReading.pidCommand)
        _ = try await workspace.waitForText { TermTabReading.pids(in: $0).count > before }
        return TermTabReading.pids(in: workspace.terminalText).last
    }

    /// The process `pid` runs and descends from the copy (`ps`, read-only).
    func descendsFromCopy(_ pid: Int32) async throws -> Bool {
        let tree = try await workspace.processTree()
        return tree.descendants(of: context.pid).contains { $0.pid == pid }
    }
}
