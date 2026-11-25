import ApplicationServices
import Foundation
import LiveCheckCore

/// Driving the copy for the V1 checks, every event through `InputGate`: open fixture projects (by path, like
/// `open -a <copy> <folder>`), focus the Kite terminal (AXFocused, else a PID-posted click), type harmless commands,
/// ⌃C, new terminal tabs from the File menu, close projects by the tile's "Close Project" action, and quit with the
/// Terminate question answered by AXPress.
extension V1Workspace {
    /// Opens `projects/<name>` for each name, one after the other, and waits until each is the shown project.
    func openProjects(_ names: [String]) async throws {
        for name in names {
            try await context.openWithCopy([context.fixture("projects/\(name)")])
            guard try await Waiter.until(timeout: Timing.projectOpenTimeout, { isShowing(name) }) else {
                throw notShown(name, "after opening it by path")
            }
        }
    }

    /// Waits until the shown project's Kite terminal text area exists.
    func waitForTerminal() async throws -> Bool {
        try await Waiter.until(timeout: Timing.projectOpenTimeout) {
            frontWindow.flatMap { terminal(in: $0) } != nil
        }
    }

    func focusTerminal() async throws {
        guard let window = frontWindow, let area = terminal(in: window) else {
            throw V1CheckError.notFound("the Kite terminal text area (\"\(V1Labels.terminal)\") of the front window")
        }
        if isFocused(area) {
            return
        }
        do {
            try context.gate.setAttribute(kAXFocusedAttribute, to: kCFBooleanTrue, on: area)
        } catch InputGateError.accessibilityFailed {
            context.log("terminal focus: setting AXFocused failed; trying a PID-posted click")
        }
        if try await Waiter.until(timeout: Timing.defaultWait, { isFocused(area) }) {
            return
        }
        guard let point = centre(of: area) else { throw V1CheckError.notFound("the terminal's frame") }
        context.log("terminal focus: PID-posted click at the terminal's centre (the real cursor does not move)")
        try await context.gate.click(at: point)
        guard try await Waiter.until(timeout: Timing.defaultWait, { isFocused(area) }) else {
            throw V1CheckError.notFound("keyboard focus in the terminal after AXFocused and a PID-posted click")
        }
    }

    /// Types `command` into the shown project's terminal and presses Return.
    func run(_ command: String) async throws {
        try await focusTerminal()
        try await context.gate.type(command)
        try await context.gate.send(KeyStroke(.returnKey))
    }

    /// ⌃C in the shown project's terminal.
    func interrupt() async throws {
        try await focusTerminal()
        try await context.gate.send(KeyStroke(.c, [.control]))
    }

    func waitForText(timeout: Duration = Timing.terminalOutputTimeout, _ test: (String) -> Bool) async throws -> Bool {
        try await Waiter.until(timeout: timeout) { test(terminalText) }
    }

    /// Prints a marker and waits for it: the shell of the shown terminal answers.
    func shellAnswers(tag: String) async throws -> Bool {
        try await run(V1Ticker.markerCommand(tag: tag))
        return try await waitForText { V1Ticker.showsMarker(in: $0, tag: tag) }
    }

    /// Presses Terminate when the Terminate / Cancel question shows. Returns whether it did.
    func answerTerminateIfAsked() throws -> Bool {
        guard let button = terminateButton else { return false }
        context.log("Terminate / Cancel question shown; pressing Terminate (AXPress)")
        try context.gate.press(button)
        return true
    }

    /// Closes every open project by its tile's "Close Project" action (answering Terminate if asked) until no
    /// project window is left.
    func closeAllProjects() async throws {
        while let window = frontWindow, let last = tiles(in: window).last {
            let name = last.label ?? "?"
            guard let action = last.actionNames.first(where: { V1ActionName.matches($0, V1Labels.closeProjectAction) })
            else { throw V1CheckError.notFound("the \"\(V1Labels.closeProjectAction)\" action of tile \(name)") }
            try context.gate.perform(action, on: last)
            let closed = try await Waiter.until(timeout: Timing.projectOpenTimeout) {
                _ = try answerTerminateIfAsked()
                return projectWindows.allSatisfy { tile(name, in: $0) == nil }
            }
            guard closed else { throw V1CheckError.timedOut("closing project \(name)") }
        }
    }

    /// Quits the copy normally (it saves its state); a Terminate question is answered by AXPress meanwhile.
    func quitCleanly() async throws {
        let watcher = Task { @MainActor in
            _ = try await Waiter.until(timeout: Timing.terminateWait) { try answerTerminateIfAsked() }
        }
        defer { watcher.cancel() }
        try await context.quitCopy()
    }

    // MARK: Engine setting (the copy's own domain only)

    /// New terminal tabs use the Kite engine (its text is readable by AX; SwiftTerm's view exposes none). With
    /// `--engine`, the forced engine instead (a forced SwiftTerm leaves the Kite-text checks without text).
    func useKiteEngine() async throws {
        let engine = context.forcedEngine ?? .kite
        try await defaults(engine.defaultsEntry.writeArguments(domain: domain))
    }

    /// Back to the app's default engine for new tabs (running tabs keep theirs). With `--engine`, back to the forced
    /// engine (written, never deleted).
    func clearEngineSetting() async throws {
        if let engine = context.forcedEngine {
            try await defaults(engine.defaultsEntry.writeArguments(domain: domain))
        } else {
            try await defaults(["delete", domain, V1Labels.engineKey])
        }
    }

    private var domain: String {
        context.identity.bundleID
    }

    private func defaults(_ arguments: [String]) async throws {
        try CleanupPathPolicy(identity: context.identity).validate(domain)
        let result = try await context.tools.shell.run(context.tools.tool("defaults"), arguments)
        context.log("defaults \(arguments.prefix(3).joined(separator: " ")): exit \(result.status)")
    }

    private func isFocused(_ area: AXElement) -> Bool {
        app.focusedElement.map { CFEqual($0.raw, area.raw) } ?? false
    }
}
