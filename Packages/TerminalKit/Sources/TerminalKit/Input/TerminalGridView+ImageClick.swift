import AppKit
import TerminalCore

/// A plain click on a printed image path (IMAGECLICK, FR-TERM-100) or folder path (FOLDERLINK, FR-TERM-107), each with
/// its setting on (`inputBehavior`): a left press without modifiers and with click count 1 on a path the hover's check
/// found (the press must be on the underlined candidate) opens it on a release over the pressed cell. While the program
/// reports the mouse the press is kept from it (`.path`), and nothing of the click is reported; a drag off the cell
/// hands the press over, so the program can still select. Otherwise the press selects as usual and the path opens only
/// when the release leaves nothing selected. Other links and file paths keep ⌘-click. A folder waits for the
/// double-click time first (`+FolderClick`).
extension TerminalGridView {
    /// Looks at a press; true when it was taken (mouse reporting on). A press that selects may leave a pending click
    /// in `mouse.pathClick`.
    func beginPathClick(with event: NSEvent, at point: CGPoint) -> Bool {
        mouse.pathClick = nil
        let behavior = inputBehavior()
        guard mouse.gesture == nil, !drawnRows.isEmpty,
              TerminalMouseRouter.isPlainClick(clickCount: event.clickCount, flags: event.modifierFlags),
              behavior.opensImagePathsOnClick || behavior.opensFolderPathsOnClick
        else {
            return false
        }
        let position = textPosition(at: point, granularity: .word)
        guard let target = foundPath(
            at: position, link: TerminalLinkHit.link(at: position, in: engine.reader()),
            images: behavior.opensImagePathsOnClick, folders: behavior.opensFolderPathsOnClick
        ) else {
            return false
        }
        let modes = engine.modes
        if TerminalMouseRouter.reportsPress(modes: modes, flags: event.modifierFlags, isAtBottom: viewport.isAtBottom) {
            mouse.gesture = .path(target, pressed: position, cell: gridCell(at: point))
            return true
        }
        mouse.pathClick = (target, position)
        return false
    }

    /// A selection drag left the pressed cell: the pending click is dropped.
    func dropPathClick(ifOff point: CGPoint) {
        if let pending = mouse.pathClick, textPosition(at: point, granularity: .word) != pending.pressed {
            mouse.pathClick = nil
        }
    }

    /// The release of a selecting press: opens the pending path when nothing got selected and the pointer is on the
    /// pressed cell.
    func finishPathClick(at point: CGPoint) {
        guard let pending = mouse.pathClick else {
            return
        }
        mouse.pathClick = nil
        guard !hasSelection, textPosition(at: point, granularity: .word) == pending.pressed else {
            return
        }
        openClickedPath(pending.target, keptCell: nil)
    }

    /// The pointer moved during a `.path` press. Off the pressed cell it is a drag, which is the program's: it gets the
    /// press it was not given, then the motion.
    func handOverPathPress(with event: NSEvent, at point: CGPoint) {
        guard case let .path(_, pressed, cell) = mouse.gesture,
              textPosition(at: point, granularity: .word) != pressed
        else {
            return
        }
        mouse.gesture = .reporting(.left)
        mouse.lastReportedCell = cell
        report(.press, .left, at: cell, modifiers: event.modifierFlags, modes: engine.modes)
        reportMotion(.left, with: event, at: point)
    }

    /// The image or folder path at `position` once it was found, as a target under the reading that named it; `nil`
    /// before its check found it, off that reading's cells, or for a kind not asked for. `link` is the link hit there.
    func foundPath(
        at position: TerminalTextPosition, link: TerminalLinkTarget?, images: Bool, folders: Bool
    ) -> TerminalLinkTarget? {
        if images, let image = link?.imagePath {
            let shown = imagePathVerifier.shownCandidate(image, projectRoot: projectRoot, shellFolder: pathLinkFolder)
            if let shown, shown.covers(position) {
                folderPathVerifier.reset()
                return TerminalLinkTarget(imagePath: image, candidate: shown)
            }
        } else {
            imagePathVerifier.reset()
        }
        guard folders, let folder = TerminalLinkHit.folderPath(at: position, in: engine.reader()) else {
            folderPathVerifier.reset()
            return nil
        }
        let shown = folderPathVerifier.shownCandidate(folder, projectRoot: nil, shellFolder: { nil })
        return shown.map { TerminalLinkTarget(folderPath: folder, candidate: $0) }
    }
}
