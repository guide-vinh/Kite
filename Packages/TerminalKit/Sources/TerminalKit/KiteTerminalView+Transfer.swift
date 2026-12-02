import AppKit
import SwiftTerm
import TerminalCore

/// Drops and ⌘V of files and images on the SwiftTerm view (step 50 W2, A8; `TerminalTransferController`). SwiftTerm
/// registers no drag types; this view takes file URL and text drops itself. A drop, and a paste of file URLs, type
/// through `onInsertText` (the session's `insert(text:)`: bracketed when the program set mode 2004, the multi-line
/// question otherwise), and so does pasted text. Nothing is logged.
extension KiteTerminalView {
    func installTransfer() {
        registerForDraggedTypes(TerminalTransferContent.dropTypes)
        transfer.install(in: self)
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        transfer.draggingEntered(sender)
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        transfer.draggingUpdated(sender)
    }

    override func draggingExited(_: (any NSDraggingInfo)?) {
        transfer.draggingEnded()
    }

    override func draggingEnded(_: any NSDraggingInfo) {
        transfer.draggingEnded()
    }

    /// Types the drop at the cursor and puts keyboard focus in this terminal.
    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        guard let text = transfer.performDrop(sender) else {
            return false
        }
        window?.makeFirstResponder(self)
        onInsertText?(text)
        return true
    }

    /// ⌘V (`paste(_:)`): file URLs type their escaped paths; text goes the same way (`pasteText`); an image alone goes
    /// to `TerminalTransferController.pasteImage` (⌃V in Claude Code or Codex, else the hint).
    func pasteTransfer(_: Any) {
        switch TerminalTransferContent.pasted(from: transfer.pasteboard) {
        case let .fileURLs(urls):
            if let text = TerminalShellEscaping.text(forFileURLs: urls) {
                onInsertText?(text)
            }
        case let .text(text):
            pasteText(text)
        case .image:
            transfer.pasteImage(pastesIntoAgents: inputBehavior().pastesImagesIntoAgents) { [weak self] bytes in
                self?.send(data: bytes[...])
            }
        case nil:
            return
        }
    }

    /// Text goes through the session's `insert(text:)` (`onInsertText`), the same path as the Kite engine's paste:
    /// `PasteEncoder` strips control characters (so a pasted `ESC [201~` cannot end a bracketed paste early and run
    /// what follows), multi-line text outside bracketed paste asks first, and a paste over the cap shows the notice.
    /// Marked text (an IME composition) ends first, as SwiftTerm's own paste does.
    private func pasteText(_ text: String) {
        unmarkText()
        onInsertText?(text)
    }
}
