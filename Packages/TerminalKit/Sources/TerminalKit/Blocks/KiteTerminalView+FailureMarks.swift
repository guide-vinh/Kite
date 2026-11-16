import AppKit
import SwiftTerm
import TerminalCore

/// The failed-command marks on the SwiftTerm view (brief 49 Peer 4, FR-TERM-24): updated at once on a scroll, a resize
/// and a buffer switch, and at most every `TerminalKitTiming.failureMarkOutputRefresh` while output arrives.
extension KiteTerminalView {
    /// The marks live in the superview (`TerminalFailureMarkView.place(beside:)`), so SwiftTerm keeps clipping its own
    /// drawing (step 49 Lead check: unclipped, its scrolled-off rows drew over the terminal tab strip on screen). They
    /// follow the view into a new superview and leave with it.
    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        transfer.layout() // The drop highlight lives in the superview too (step 50 X4b).
        guard superview != nil else {
            failureMarkView.removeFromSuperview()
            return
        }
        updateFailureMarks()
    }

    /// Shows the marks of the prompts in view whose command failed. Nothing before SwiftTerm's setup ran, nothing
    /// without shell integration (`promptRecords` unset), nothing on the alternate buffer.
    func updateFailureMarks() {
        guard isOverlayScrollerReady else {
            return
        }
        failureMarkView.place(beside: self)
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
