import AppKit
import TerminalCore

/// Opening a plainly clicked path (FOLDERLINK, FR-TERM-107). An image opens at once, inside Kite. A folder brings
/// Finder to the front, so it waits for the user's double-click time: without that the second click of a double click
/// could land on a file in the new Finder window and open it. A second press cancels the wait and selects as usual.
extension TerminalGridView {
    /// `keptCell`: where the press was that a program reporting the mouse was not given; `nil` without reporting.
    func openClickedPath(_ target: TerminalLinkTarget, keptCell: TerminalCursorPosition?) {
        guard let folder = target.folderPath else {
            openLinkTarget(target)
            return
        }
        let delay = mouse.folderOpenDelay()
        let task = Task { [weak self] in
            do {
                try await Task.sleep(for: delay)
            } catch {
                return // Cancelled by the next press.
            }
            self?.mouse.waitingFolder = nil
            self?.openFolderPath(folder)
        }
        mouse.waitingFolder = (task, keptCell)
    }

    /// Any press ends the wait. When it is the second of a double click, a program that reports the mouse now gets the
    /// first click too, so it sees the whole double click.
    func cancelWaitingFolder(with event: NSEvent) {
        guard let waiting = mouse.waitingFolder else {
            return
        }
        waiting.task.cancel()
        mouse.waitingFolder = nil
        guard event.clickCount > 1, let cell = waiting.keptCell, TerminalMouseRouter.reportsPress(
            modes: engine.modes, flags: event.modifierFlags, isAtBottom: viewport.isAtBottom
        ) else {
            return
        }
        report(.press, .left, at: cell, modifiers: event.modifierFlags, modes: engine.modes)
        report(.release, .left, at: cell, modifiers: event.modifierFlags, modes: engine.modes)
    }

    /// Looks the folder up again off the main actor, then shows it in Finder through `linkHandler`. The task is kept in
    /// `pathLinkTask`.
    func openFolderPath(_ folder: TerminalImagePath) {
        pathLinkTask = TerminalLinkDispatch.openFolderPath(folder, handler: linkHandler, logger: logger)
    }
}
