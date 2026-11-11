import AppKit
import SwiftTerm
import TerminalCore

/// The failed-command marks on the SwiftTerm view (brief 49 Peer 4, FR-TERM-24): updated at once on a scroll, a resize
/// and a buffer switch, and at most every `TerminalKitTiming.failureMarkOutputRefresh` while output arrives.
extension KiteTerminalView {
    /// Shows the marks of the prompts in view whose command failed. Nothing before SwiftTerm's setup ran, nothing
    /// without shell integration (`promptRecords` unset), nothing on the alternate buffer.
    func updateFailureMarks() {
        guard isOverlayScrollerReady else {
            return
        }
        failureMarkView.place(in: self)
        let terminal = getTerminal()
        let rowHeight = getOptimalFrameSize().height / CGFloat(max(terminal.rows, 1))
        guard promptRecords != nil, !terminal.isCurrentBufferAlternate else {
            failureMarkView.show([], rowHeight: rowHeight)
            return
        }
        let top = terminal.buffer.totalLinesTrimmed + terminal.getTopVisibleRow()
        let shown = 0 ..< terminal.rows
        let marks = TerminalCommandBlocks.failedPrompts(in: currentPromptRecords).compactMap { failed in
            shown.contains(failed.line - top)
                ? TerminalFailureMarkView.Mark(row: failed.line - top, exitStatus: failed.exitStatus) : nil
        }
        failureMarkView.show(marks, rowHeight: rowHeight)
    }

    /// After output: one update once `TerminalKitTiming.failureMarkOutputRefresh` has passed (later chunks join it).
    func queueFailureMarkRefresh() {
        guard promptRecords != nil, !isFailureMarkRefreshQueued else {
            return
        }
        isFailureMarkRefreshQueued = true
        Task { @MainActor [weak self] in
            // A cancelled sleep only ends the wait early; the marks are updated either way.
            try? await Task.sleep(for: TerminalKitTiming.failureMarkOutputRefresh)
            self?.isFailureMarkRefreshQueued = false
            self?.updateFailureMarks()
        }
    }
}
