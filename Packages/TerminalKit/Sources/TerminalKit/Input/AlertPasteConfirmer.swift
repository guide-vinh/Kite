import AppKit
import TerminalCore

/// The production `TerminalPasteConfirming`: an `NSAlert` sheet on the view's window, or an app-modal alert when the
/// view has no window. [design choice] Paste is the default button (Return); Cancel answers Escape in every language.
@MainActor
final class AlertPasteConfirmer: TerminalPasteConfirming {
    init() {}

    func confirmPaste(lineCount: Int, for view: NSView) async -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = TerminalPasteStrings.confirmTitle
        alert.informativeText = TerminalPasteStrings.confirmMessage(lineCount: lineCount)
        alert.addButton(withTitle: TerminalPasteStrings.confirmPaste)
        let cancel = alert.addButton(withTitle: TerminalPasteStrings.confirmCancel)
        cancel.keyEquivalent = String(TerminalInputConstants.escapeCharacter)
        return await run(alert, for: view) == .alertFirstButtonReturn
    }

    func reportPasteTooLarge(byteCount: Int, limit: Int, for view: NSView) async {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = TerminalPasteStrings.tooLargeTitle
        alert.informativeText = TerminalPasteStrings.tooLargeMessage(byteCount: byteCount, limit: limit)
        alert.addButton(withTitle: TerminalPasteStrings.tooLargeOK)
        _ = await run(alert, for: view)
    }

    private func run(_ alert: NSAlert, for view: NSView) async -> NSApplication.ModalResponse {
        guard let window = view.window else {
            return alert.runModal()
        }
        return await alert.beginSheetModal(for: window)
    }
}
