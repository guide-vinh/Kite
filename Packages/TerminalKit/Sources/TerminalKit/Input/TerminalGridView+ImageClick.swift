import AppKit
import TerminalCore

/// A plain click on a printed image path (IMAGECLICK, FR-TERM-100): with "Open image paths with a single click" on
/// (`inputBehavior`), a left press without modifiers and with click count 1 on an image path whose file was found
/// (`imagePathVerifier`, the hover's check; the press must be on the underlined candidate) opens the image viewer on a
/// release over the pressed cell. While the program reports the mouse the press is taken like a ⌘-press on a link
/// (the `.link` gesture): nothing is reported and nothing selects. Otherwise the press selects as usual and the path
/// opens only when the release leaves nothing selected; a drag off the pressed cell selects and opens nothing. Other
/// links and file paths keep ⌘-click.
extension TerminalGridView {
    /// Looks at a press; true when it was taken (mouse reporting on). A press that selects may leave a pending click
    /// in `mouse.imageClick`.
    func beginImageClick(with event: NSEvent, at point: CGPoint) -> Bool {
        mouse.imageClick = nil
        guard mouse.gesture == nil,
              TerminalMouseRouter.isPlainClick(clickCount: event.clickCount, flags: event.modifierFlags),
              inputBehavior().opensImagePathsOnClick,
              let (image, target, position) = foundImagePath(at: point)
        else {
            return false
        }
        let modes = engine.modes
        if TerminalMouseRouter.reportsPress(modes: modes, flags: event.modifierFlags, isAtBottom: viewport.isAtBottom) {
            mouse.gesture = .link(target, pressed: position)
            return true
        }
        mouse.imageClick = (image, position)
        return false
    }

    /// A selection drag left the pressed cell: the pending image click is dropped.
    func dropImageClick(ifOff point: CGPoint) {
        if let pending = mouse.imageClick, textPosition(at: point, granularity: .word) != pending.pressed {
            mouse.imageClick = nil
        }
    }

    /// The release of a selecting press: opens the pending image when nothing got selected and the pointer is on the
    /// pressed cell.
    func finishImageClick(at point: CGPoint) {
        guard let pending = mouse.imageClick else {
            return
        }
        mouse.imageClick = nil
        guard !hasSelection, textPosition(at: point, granularity: .word) == pending.pressed else {
            return
        }
        openImagePath(pending.image, action: .view)
    }

    /// The image path at `point` once its file was found, with the target of its found candidate and the pressed
    /// cell; `nil` off one, before the check found it, or off the found candidate's cells.
    private func foundImagePath(
        at point: CGPoint
    ) -> (TerminalImagePath, TerminalLinkTarget, TerminalTextPosition)? {
        guard !drawnRows.isEmpty else {
            return nil
        }
        let position = textPosition(at: point, granularity: .word)
        guard let image = TerminalLinkHit.link(at: position, in: engine.reader())?.imagePath,
              let candidate = imagePathVerifier.shownCandidate(
                  image, projectRoot: projectRoot, shellFolder: pathLinkFolder
              ),
              candidate.cellRanges.contains(where: { $0.contains(position) })
        else {
            return nil
        }
        return (image, TerminalLinkTarget(imagePath: image, candidate: candidate), position)
    }
}
