import AppKit
import TerminalCore

/// Paste (TE-IN-11, view side): the pasteboard's text through `PasteEncoder`, bracketed when the program set mode
/// 2004. Over `TerminalLimits.maxPasteBytes` (encoded) nothing is sent and the user is told; without bracketed paste
/// a text with a line break is sent only after the user confirms (Q11, `PasteGuard`). Pasted text is never logged.
/// Step 50 A8: file URLs paste their escaped paths the same way, and an image alone goes to
/// `TerminalTransferController.pasteImage` (⌃V in Claude Code or Codex, else the hint).
extension TerminalGridView: NSUserInterfaceValidations {
    @objc func paste(_: Any?) {
        switch TerminalTransferContent.pasted(from: pasteboard) {
        case let .fileURLs(urls):
            if let text = TerminalShellEscaping.text(forFileURLs: urls) {
                paste(text: text)
            }
        case let .text(text):
            paste(text: text)
        case .image:
            transfer.pasteImage(pastesIntoAgents: inputBehavior().pastesImagesIntoAgents) { [weak self] bytes in
                self?.send(bytes)
            }
        case nil:
            return
        }
    }

    /// Sends `text` as a paste. A plain paste is sent at once (nil); one that needs a dialog returns the task that
    /// shows it and sends the bytes only on "Paste".
    @discardableResult
    func paste(text: String) -> Task<Void, Never>? {
        input.typed.forget() // The input method must not read back across a paste.
        let bracketed = engine.modes.bracketedPaste
        let bytes = PasteEncoder.encode(text, bracketed: bracketed)
        let confirmer = pasteConfirmer
        if PasteGuard.isTooLarge(encodedByteCount: bytes.count) {
            logger.notice("Paste refused: \(bytes.count, privacy: .public) bytes over the limit")
            let limit = TerminalLimits.maxPasteBytes
            return Task { await confirmer.reportPasteTooLarge(byteCount: bytes.count, limit: limit, for: self) }
        }
        guard PasteGuard.needsConfirmation(text: text, bracketed: bracketed) else {
            send(bytes)
            return nil
        }
        let lineCount = PasteGuard.lineCount(of: text)
        return Task {
            guard await confirmer.confirmPaste(lineCount: lineCount, for: self) else {
                return
            }
            send(bytes)
        }
    }

    /// Paste needs a file URL, text or an image on the pasteboard, Copy and Copy Clean a non-empty selection; Select
    /// All is always enabled; the find actions as `validateFindAction(tag:)` says (T12).
    func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        switch item.action {
        case #selector(paste(_:)):
            pasteboard.availableType(from: [.fileURL, .string] + TerminalTransferContent.imageTypes) != nil
        case #selector(copy(_:)), #selector(copyClean(_:)):
            hasSelection
        case #selector(selectAll(_:)):
            true
        case #selector(performTextFinderAction(_:)):
            validateFindAction(tag: item.tag)
        case #selector(selectLastCommandOutput(_:)), #selector(copyLastCommandOutput(_:)):
            !(lastCommandOutput() ?? "").isEmpty // Brief 49 P4: the context menu's output items.
        case TerminalContextMenuAction.openImage, TerminalContextMenuAction.quickLookImage:
            TerminalImageMenuPayload.request(from: item) != nil // G11.
        default:
            false
        }
    }
}
