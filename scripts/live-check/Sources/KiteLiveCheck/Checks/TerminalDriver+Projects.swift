import ApplicationServices
import Foundation
import LiveCheckCore

/// Commands in the shown project's terminal whatever its engine, the running `sleep` read from the process list, and
/// files opened from the file tree (L, M, O, P, 42.8).
extension TerminalDriver {
    /// Focuses the shown terminal: the Kite text area by AXFocused (`V1Workspace.focusTerminal`), else a PID-posted
    /// click in the terminal panel (for a terminal without an AX text area).
    func focusAnyTerminal() async throws {
        let window = try window()
        if workspace.terminal(in: window) != nil {
            try await workspace.focusTerminal()
        } else {
            try await clickIntoTerminal(window)
        }
    }

    /// Types `command` and Return into the shown project's terminal.
    func type(_ command: String) async throws {
        try await focusAnyTerminal()
        try await context.gate.type(command)
        try await context.gate.send(KeyStroke(.returnKey))
    }

    /// ⌃C in the shown project's terminal.
    func interrupt() async throws {
        try await focusAnyTerminal()
        try await context.gate.send(KeyStroke(.c, [.control]))
    }

    /// The command line of the long `sleep` the checks start.
    static var sleepCommand: String {
        "sleep \(Timing.terminalSleepArgument)"
    }

    /// Whether a `sleep <terminalSleepArgument>` runs under the copy (read-only `ps`).
    func sleepRuns() async throws -> Bool {
        try await workspace.processTree().descendants(of: context.pid).contains { $0.arguments == Self.sleepCommand }
    }

    /// Waits until the long `sleep` runs (`true`) or is gone (`false`).
    func waitForSleep(_ running: Bool) async throws -> Bool {
        try await Waiter.until(timeout: Timing.terminalOutputTimeout) { try await sleepRuns() == running }
    }

    /// Opens a file of the shown project by selecting its file tree row (`AXSelected`; a selection opens the file,
    /// `FileTreeView`) and waits for its editor tab.
    func openFromTree(_ fileName: String) async throws {
        let window = try window()
        let row = AXSearch.all(AXQuery(role: kAXRowRole), under: window).first { row in
            AXSearch.first(AXQuery(value: fileName), under: row) != nil
                || AXSearch.first(AXQuery(label: fileName), under: row) != nil
        }
        guard let row else { throw V1CheckError.notFound("the file tree row \(fileName)") }
        try context.gate.setAttribute(kAXSelectedAttribute, to: kCFBooleanTrue, on: row)
        guard try await Waiter.until(timeout: Timing.terminalUIWait, { hasEditorTab(fileName, in: window) }) else {
            throw V1CheckError.timedOut("an editor tab for \(fileName) after selecting its row")
        }
    }

    /// The editor's tab bar has a tab whose label names `fileName`.
    func hasEditorTab(_ fileName: String, in window: AXElement) -> Bool {
        guard let bar = AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: window) else { return false }
        return AXSearch.all(AXQuery(), under: bar).contains { $0.label?.contains(fileName) == true }
    }

    /// The rail tile names of the front window, in rail order.
    func tileNames() throws -> [String] {
        try workspace.tiles(in: window()).compactMap(\.label)
    }
}
