import ApplicationServices
import Foundation
import LiveCheckCore

/// 43.9's rail driving in either UI language (`V1Workspace` looks for the English labels only): the project window
/// = a window holding the rail group (`T43RailTexts.rail`), tiles = its buttons labelled with the folder name, the
/// tile's tooltip (`AXHelp`) and value, the Kite terminal's text area (`T43RailTexts.terminal`). Every event goes
/// through `InputGate`.
@MainActor
struct T43RailReader {
    let context: CheckContext
    let texts: T43RailTexts

    func rail(in window: AXElement) -> AXElement? {
        AXSearch.first(AXQuery(label: texts.rail), under: window)
    }

    var window: AXElement? {
        if let focused = context.app.element(kAXFocusedWindowAttribute), rail(in: focused) != nil {
            return focused
        }
        return context.app.windows.first { rail(in: $0) != nil }
    }

    func tile(_ name: String) -> AXElement? {
        guard let window, let rail = rail(in: window) else { return nil }
        return AXSearch.first(AXQuery(role: kAXButtonRole, label: name), under: rail)
    }

    /// Waits until the rail shows a tile for every name.
    func waitForTiles(_ names: [String]) async throws -> Bool {
        try await Waiter.until(timeout: Timing.projectOpenTimeout) { names.allSatisfy { tile($0) != nil } }
    }

    /// Presses `name`'s tile and waits until the window's title shows it.
    func show(_ name: String) async throws {
        guard let tile = tile(name) else { throw V1CheckError.notFound("rail tile \(name) (\(texts.rail))") }
        try context.gate.press(tile)
        guard try await Waiter.until(timeout: Timing.switchTimeout, {
            ProjectWindowTitle.shows(window?.title, project: name)
        }) else { throw V1CheckError.timedOut("\(name) shown after pressing its tile") }
    }

    /// Types `command` and Return into the shown project's Kite terminal (AXFocused, else a PID-posted click).
    func run(_ command: String) async throws {
        guard let window,
              let area = AXSearch.first(AXQuery(role: kAXTextAreaRole, label: texts.terminal), under: window)
        else { throw V1CheckError.notFound("the Kite terminal text area (\"\(texts.terminal)\")") }
        try? context.gate.setAttribute(kAXFocusedAttribute, to: kCFBooleanTrue, on: area)
        // try?: AXFocused is only the first way; the focus is checked below and a click is the fallback.
        let focused = try await Waiter.until(timeout: Timing.defaultWait) {
            context.app.focusedElement.map { CFEqual($0.raw, area.raw) } ?? false
        }
        if !focused, let point = TerminalAX.frame(of: area).map({ CGPoint(x: $0.midX, y: $0.midY) }) {
            context.log("terminal focus: PID-posted click (the real cursor does not move)")
            try await context.gate.click(at: point)
        }
        try await context.gate.type(command)
        try await context.gate.send(KeyStroke(.returnKey))
    }

    /// Rings the bell in `ringing` (its terminal, after a short sleep) and shows `other` at once; waits for
    /// `ringing`'s tile value to name the bell. Returns `ringing`'s tooltip then.
    func ringBell(in ringing: String, showing other: String) async throws -> (marked: Bool, help: String?) {
        try await show(ringing)
        try await run("sleep \(Timing.terminalBellDelayArgument); printf '\\a'")
        try await show(other)
        let marked = try await Waiter.until(timeout: Timing.terminalBellWait) {
            tile(ringing)?.valueText?.contains(texts.bellValue) == true
        }
        return (marked, tile(ringing)?.help)
    }

    /// Quits normally; a Terminate question in this language is answered by AXPress meanwhile.
    func quit() async throws {
        let watcher = Task { @MainActor in
            _ = try await Waiter.until(timeout: Timing.terminateWait) {
                guard let button = TerminalAX.anywhere(
                    AXQuery(role: kAXButtonRole, title: texts.terminate),
                    in: context.app
                ) else { return false }
                try context.gate.press(button)
                return true
            }
        }
        defer { watcher.cancel() }
        try await context.quitCopy()
    }
}
