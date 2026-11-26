import AppKit
import TerminalCore

/// Command blocks on Kite's own terminal view (brief 49 Peer 4, FR-TERM-22/23/24): jumping between prompts, the last
/// command's output, and the failed-command marks. Everything reads one engine snapshot, so the prompt records and the
/// text agree; nothing is written to the PTY.
extension TerminalGridView: TerminalLastOutputActions {
    /// Scrolls so the previous (`older`) or next marked prompt from the view's top row is the top row, clamped at the
    /// live bottom. `false`, and nothing moves, when there is no such prompt or the clamp keeps the view where it is.
    func jumpToPrompt(older: Bool) -> Bool {
        let screen = engine.snapshot()
        guard !screen.isAlternateScreenActive else {
            return false
        }
        viewport.update(TerminalLineNumbers(screen: screen))
        let records = screen.shellPromptRecords()
        guard let target = TerminalCommandBlocks.jumpTarget(from: viewport.topLine, older: older, in: records) else {
            return false
        }
        return scrollViewport(toTopLine: target)
    }

    /// The last finished command's output as Copy gives it; `nil` when there is none (`TerminalCommandBlocks`).
    func lastCommandOutput() -> String? {
        let screen = engine.snapshot()
        guard !screen.isAlternateScreenActive,
              let lines = TerminalCommandBlocks.lastOutputLines(in: screen.shellPromptRecords())
        else {
            return nil
        }
        return TerminalCommandBlocks.outputText(lines, in: TerminalBufferReader(screen: screen))
    }

    /// Selects the last finished command's output and scrolls its first line to the top when it is not all in view.
    func selectLastCommandOutputRows() -> Bool {
        let screen = engine.snapshot()
        let reader = TerminalBufferReader(screen: screen)
        guard !screen.isAlternateScreenActive,
              let lines = TerminalCommandBlocks.lastOutputLines(in: screen.shellPromptRecords()),
              let selected = TerminalCommandBlocks.outputSelection(lines, in: reader)
        else {
            return false
        }
        setSelection(selected)
        viewport.update(TerminalLineNumbers(screen: screen))
        let shown = viewport.topLine ..< viewport.topLine + viewport.lines.rows
        if !shown.contains(selected.start.line) || !shown.contains(selected.end.line) {
            scrollViewport(toTopLine: selected.start.line)
        }
        return true
    }

    /// Copies the last finished command's output to the view's pasteboard (context menu); nothing without one.
    @objc func copyLastCommandOutput(_: Any?) {
        guard let text = lastCommandOutput(), !text.isEmpty else {
            return
        }
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    /// Selects the last finished command's output (context menu).
    @objc func selectLastCommandOutput(_: Any?) {
        _ = selectLastCommandOutputRows() // A menu action has no result; the item is disabled when there is nothing.
    }

    /// Copy, Paste and the two output items (a right-click the program does not take as a mouse report); Open Image and
    /// Quick Look first on an image path (G11).
    override func menu(for event: NSEvent) -> NSMenu? {
        TerminalContextMenu.make(for: self, image: imagePath(under: event))
    }

    /// Clears the scrollback and the screen, keeping the prompt line (⌘K); the next frame redraws everything.
    func clearTerminal() {
        setSelection(nil)
        engine.clearTerminal()
        scrollViewportToBottom()
        updateFailureMarks()
    }

    /// Moves the viewport so absolute `line` is its top row (clamped); true when it moved.
    @discardableResult
    func scrollViewport(toTopLine line: Int) -> Bool {
        let before = viewport.topLine
        scrollViewport(by: viewport.topLine - line)
        return viewport.topLine != before
    }

    /// The marks live in the superview (`TerminalFailureMarkView.place(beside:)`): they follow the view into a new
    /// one and leave with it.
    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        updateFailureMarks()
        transfer.layout() // The drop highlight lives in the superview too (step 50 X4b).
    }

    /// Shows the failed-command marks of the rows in view (after output, scrolling, a resize or a clear). Reads the
    /// prompt records only while shell integration is on, and only those of the rows in view, from the engine's mark
    /// index (no snapshot, no walk over the scrollback; brief 49 fix round 2, S1).
    func updateFailureMarks() {
        placeTurnCue() // G7: the agent-turn cue follows its row the same way.
        failureMarkView.place(beside: self)
        let rowHeight = renderer.metrics.cellHeight
        let top = viewport.topLine
        let shown = 0 ..< viewport.lines.rows
        let failed = tracksPromptMarks ? engine.failedPrompts(promptLines: top ..< top + shown.count) : nil
        // The program's own screen shows no prompts.
        let marks = (failed ?? []).compactMap { failed in
            shown.contains(failed.line - top)
                ? TerminalFailureMarkView.Mark(row: failed.line - top, exitStatus: failed.exitStatus) : nil
        }
        failureMarkView.show(marks, rowHeight: rowHeight)
    }
}
