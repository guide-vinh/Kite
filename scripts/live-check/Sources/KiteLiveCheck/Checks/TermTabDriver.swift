import ApplicationServices
import Foundation
import LiveCheckCore

/// Driving the copy for the TERMTAB checks (`TT.*`), built on `L2TermDriver` → `T43Driver` → `TerminalDriver` →
/// `V1Workspace`: where the terminals are (editor tabs with the "Move to Terminal Panel" action in the editor strip,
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

    /// ⌃⌘T with the keyboard in the shown terminal (the acting one): Move Terminal Tab to Editor Area / to Panel.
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
