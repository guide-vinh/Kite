import Foundation
import LiveCheckCore

/// Setting up a V1 session: projects open with Kite terminals (their text is AX-readable).
extension V1Workspace {
    /// Opens the first project and checks that its terminal is a Kite text area, then opens the other projects.
    /// Afterwards the shown project is the last name.
    func openKiteProjects(_ names: [String]) async throws {
        guard let first = names.first else { return }
        try await openProjects([first])
        guard try await waitForTerminal() else {
            throw V1CheckError.notFound("a Kite terminal text area in \(first)")
        }
        try await openProjects(Array(names.dropFirst()))
        guard try await waitForTerminal() else {
            throw V1CheckError.notFound("a Kite terminal text area in \(names.last ?? first)")
        }
    }

    /// The fixture names `p1`…`p<count>`.
    static func projectNames(_ count: Int) -> [String] {
        (1 ... count).map { "p\($0)" }
    }

    /// Ends the session: ⌃C in each named project's terminal (switching by its tile), closes every project. Errors are
    /// logged, not thrown, so the check's own outcome stays.
    func endSession(stopping names: [String]) async {
        do {
            for name in names {
                try await show(name)
                try await interrupt()
            }
            try await closeAllProjects()
        } catch {
            context.log("session end: \(error.localizedDescription) (the copy may not be in its start state)")
        }
    }

    /// Shows `name` by pressing its rail tile, and waits for it.
    func show(_ name: String) async throws {
        if isShowing(name) {
            return
        }
        guard let window = frontWindow, let tile = tile(name, in: window) else {
            throw V1CheckError.notFound("rail tile \(name); saw \(shownReadout())")
        }
        try context.gate.press(tile)
        guard try await Waiter.until(timeout: Timing.switchTimeout, { isShowing(name) }) else {
            throw notShown(name, "after pressing its tile")
        }
    }
}
