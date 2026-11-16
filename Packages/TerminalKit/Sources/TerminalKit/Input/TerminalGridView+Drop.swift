import AppKit

/// Drops of files and text on Kite's own terminal view (step 50 W2; `TerminalTransferController`): the escaped paths
/// or the text go through the view's paste path (`paste(text:)`: bracketed in mode 2004, the multi-line question and
/// the size limit otherwise), and keyboard focus moves to this terminal. Nothing is logged.
extension TerminalGridView {
    func installTransfer() {
        transfer.pasteboard = pasteboard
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

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        guard let text = transfer.performDrop(sender) else {
            return false
        }
        window?.makeFirstResponder(self)
        paste(text: text)
        return true
    }
}
