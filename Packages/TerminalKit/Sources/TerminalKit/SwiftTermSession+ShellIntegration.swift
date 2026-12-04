import AppKit
import CoreKit
import SwiftTerm
import TerminalCore

/// Shell integration (brief 49 Peer 1, FR-TERM-19) and inserted text on the SwiftTerm engine.
///
/// SwiftTerm keeps parsing OSC 133 itself (its prompt marks, on `BufferLine`, survive reflow); it does not keep `D`'s
/// exit status or any command text, and a handler for 133 would replace its own. So Kite's script sends every mark
/// as OSC 633 as well, and only 633 is registered here: it feeds the same `ShellIntegrationMonitor` as Kite's own
/// terminal and the `SwiftTermPromptLog`.
public extension SwiftTermSession {
    var shellIntegrationStatus: ShellIntegrationStatus {
        shellIntegration.status
    }

    var onShellIntegrationStatusChange: (@MainActor (ShellIntegrationStatus) -> Void)? {
        get { shellIntegration.onStatusChange }
        set { shellIntegration.onStatusChange = newValue }
    }

    var onShellCommand: (@MainActor (ShellCommand) -> Void)? {
        get { shellIntegration.onCommand }
        set { shellIntegration.onCommand = newValue }
    }

    /// As a paste (TE-IN-11 rules, shared with Kite's terminal): bracketed when the program set mode 2004; otherwise
    /// a text with a line break asks first, and one over `TerminalLimits.maxPasteBytes` is refused with a notice.
    /// Adds nothing. The text is never logged.
    /// Through the view, as a typed key (`onUserInput` fires, as for the paste).
    func press(_ key: TerminalSessionKey) {
        terminalView.send(data: key.bytes[...])
    }

    var isBracketedPasteOn: Bool {
        terminalView.getTerminal().bracketedPasteMode
    }

    func insert(text: String) {
        let bracketed = terminalView.getTerminal().bracketedPasteMode
        let bytes = PasteEncoder.encode(text, bracketed: bracketed)
        let view = terminalView
        let confirmer = pasteConfirmer
        if PasteGuard.isTooLarge(encodedByteCount: bytes.count) {
            let limit = TerminalLimits.maxPasteBytes
            Task { await confirmer.reportPasteTooLarge(byteCount: bytes.count, limit: limit, for: view) }
            return
        }
        guard PasteGuard.needsConfirmation(text: text, bracketed: bracketed) else {
            view.send(data: bytes[...])
            return
        }
        let lineCount = PasteGuard.lineCount(of: text)
        Task {
            if await confirmer.confirmPaste(lineCount: lineCount, for: view) {
                view.send(data: bytes[...])
            }
        }
    }

    /// The prompts of the normal buffer, oldest first, in scroll-invariant line numbers (`SwiftTermPromptLog`).
    func shellPromptRecords() -> [TerminalPromptRecord] {
        promptLog.records(in: terminalView.getTerminal())
    }
}

extension SwiftTermSession {
    /// Registers the OSC 633 handler. SwiftTerm calls it on the main thread while it feeds output: the mark is noted
    /// against the cursor's line at once, and handled after the chunk (`handlePendingShellMarks`).
    func registerShellIntegrationHandler(on view: KiteTerminalView) {
        let code = ShellIntegrationDecoder.shellIntegrationNumber
        view.getTerminal().registerOscHandler(code: code) { [weak self] data in
            MainActor.assumeIsolated {
                self?.receiveShellIntegration(data)
            }
        }
    }

    private func receiveShellIntegration(_ payload: ArraySlice<UInt8>) {
        guard let mark = shellIntegration.decode(payload) else {
            return
        }
        promptLog.record(mark, in: terminalView.getTerminal())
        pendingShellMarks.append(mark)
    }

    /// Hands the marks of the last chunk to the monitor, in order.
    func handlePendingShellMarks() {
        let marks = pendingShellMarks
        pendingShellMarks = []
        for mark in marks {
            shellIntegration.handle(mark)
        }
    }
}
