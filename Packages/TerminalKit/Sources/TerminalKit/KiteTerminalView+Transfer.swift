import AppKit
import SwiftTerm
import TerminalCore

/// Drops and ⌘V of files and images on the SwiftTerm view (step 50 W2, A8; `TerminalTransferController`). SwiftTerm
/// registers no drag types; this view takes file URL and text drops itself. A drop, and a paste of file URLs, type
/// through `onInsertText` (the session's `insert(text:)`: bracketed when the program set mode 2004, the multi-line
/// question otherwise). Text keeps SwiftTerm's own paste bytes. Nothing is logged.
extension KiteTerminalView {
    /// SwiftTerm's own bracketed paste markers (`EscapeSequences.bracketedPasteStart` / `End`, `CSI 200 ~` and
    /// `CSI 201 ~`), which are mutable statics there.
    private static let bracketedPasteStart: [UInt8] = [0x1B, 0x5B, 0x32, 0x30, 0x30, 0x7E]
    private static let bracketedPasteEnd: [UInt8] = [0x1B, 0x5B, 0x32, 0x30, 0x31, 0x7E]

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

    /// ⌘V (`paste(_:)`): file URLs type their escaped paths; text is pasted as SwiftTerm pastes it; an image alone
    /// goes to `TerminalTransferController.pasteImage` (⌃V in Claude Code or Codex, else the hint).
    func pasteTransfer(_ sender: Any) {
        switch TerminalTransferContent.pasted(from: transfer.pasteboard) {
        case let .fileURLs(urls):
            if let text = TerminalShellEscaping.text(forFileURLs: urls) {
                onInsertText?(text)
            }
        case let .text(text):
            pasteText(text, sender: sender)
        case .image:
            transfer.pasteImage(pastesIntoAgents: inputBehavior().pastesImagesIntoAgents) { [weak self] bytes in
                self?.send(data: bytes[...])
            }
        case nil:
            return
        }
    }

    /// The bytes of SwiftTerm's own paste (`MacTerminalView.insertText(_:replacementRange:isPaste:)` without kitty
    /// flags, which `kittyKeyboardFilter` keeps off): marked text ends, then the text, bracketed in mode 2004. With
    /// flags somehow set, SwiftTerm's own paste runs. A paste over the cap goes to the notice instead.
    private func pasteText(_ text: String, sender: Any) {
        let terminal = getTerminal()
        guard terminal.keyboardEnhancementFlags.isEmpty else {
            super.paste(sender)
            return
        }
        let bracketed = terminal.bracketedPasteMode
        // Step 50 A13: over `TerminalLimits.maxPasteBytes` the session's `insert(text:)` refuses it whole with the
        // notice, as the Kite engine does; below it SwiftTerm sends it as before.
        if PasteGuard.isTooLarge(encodedByteCount: PasteEncoder.encode(text, bracketed: bracketed).count) {
            onInsertText?(text)
            return
        }
        unmarkText()
        if bracketed {
            send(data: Self.bracketedPasteStart[...])
        }
        send(txt: text)
        if bracketed {
            send(data: Self.bracketedPasteEnd[...])
        }
    }
}
