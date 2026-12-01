import AppKit
import TerminalCore

/// A plain click on a printed image path in the SwiftTerm view (IMAGECLICK, FR-TERM-100), as on the Kite engine
/// (`TerminalGridView+ImageClick`): with "Open image paths with a single click" on, a left press with click count 1
/// and no modifier on an image path whose file was found (the hover's check, `pathHover`; on the found candidate's
/// cells) shows the image on a release over the pressed cell. While the program reports the mouse the press is taken
/// like a ⌘-press (`pathLinkPress`): SwiftTerm never sees it, so nothing is reported. Otherwise SwiftTerm selects as
/// usual and the path opens only when the release leaves nothing selected; a drag off the pressed cell opens nothing.
extension KiteTerminalView {
    /// Looks at a press; true when it was taken (mouse reporting on). A press SwiftTerm handles may leave a pending
    /// click in `imageClickPress`.
    func beginImageClick(with event: NSEvent) -> Bool {
        imageClickPress = nil
        guard TerminalMouseRouter.isPlainClick(clickCount: event.clickCount, flags: event.modifierFlags),
              inputBehavior().opensImagePathsOnClick, let cell = bufferCell(of: event),
              let image = pathHover.foundImagePath(column: cell.column, row: cell.row)
        else {
            return false
        }
        let press = KiteTerminalPathPress(column: cell.column, row: cell.row, image: image)
        if allowMouseReporting, getTerminal().mouseMode != .off {
            pathLinkPress = press
            return true
        }
        imageClickPress = press
        return false
    }

    /// A drag left the pressed cell: the pending image click is dropped.
    func dropImageClick(ifOff event: NSEvent) {
        guard let press = imageClickPress else {
            return
        }
        if let cell = bufferCell(of: event), cell.column == press.column, cell.row == press.row {
            return
        }
        imageClickPress = nil
    }

    /// The release of a press SwiftTerm handled: shows the pending image when nothing is selected and the pointer is
    /// on the pressed cell.
    func finishImageClick(with event: NSEvent) {
        guard let press = imageClickPress else {
            return
        }
        imageClickPress = nil
        guard !selectionActive, let image = press.image, let cell = bufferCell(of: event), cell.column == press.column,
              cell.row == press.row
        else {
            return
        }
        onImagePathClick?(image, .view)
    }
}
