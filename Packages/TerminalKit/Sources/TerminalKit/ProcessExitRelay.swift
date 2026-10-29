import SwiftTerm

/// `LocalProcessTerminalView.processDelegate`: reports the natural end of the shell process.
///
/// Title updates are taken from `TerminalDelegateProxy`, so the title callbacks here are intentionally unused.
@MainActor
final class ProcessExitRelay: @preconcurrency LocalProcessTerminalViewDelegate {
    /// Receives SwiftTerm's raw `waitpid` status (`nil` = unknown).
    var onProcessTerminated: ((Int32?) -> Void)?

    func sizeChanged(source _: LocalProcessTerminalView, newCols _: Int, newRows _: Int) {
        // SwiftTerm already resized the PTY before calling this; nothing else to do.
    }

    func setTerminalTitle(source _: LocalProcessTerminalView, title _: String) {
        // Handled by TerminalDelegateProxy.setTerminalTitle.
    }

    func hostCurrentDirectoryUpdate(source _: TerminalView, directory _: String?) {
        // OSC 7 directory reports are not used in Phase 1.
    }

    func processTerminated(source _: TerminalView, exitCode: Int32?) {
        onProcessTerminated?(exitCode)
    }
}
