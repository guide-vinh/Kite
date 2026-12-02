import AppKit
import CoreKit
import TerminalCore

/// The view side of a `KiteTerminalSession`: input to the PTY, grid size to `TIOCSWINSZ`, host changes after each
/// wake, theme and font, and the foreground activity for the rail and close-confirm (TE-PTY-11).
public extension KiteTerminalSession {
    /// `.idle` before the spawn returned, after `terminate()` and after the exit; otherwise the injected inspector
    /// reads the PTY's foreground group (Claude detection is the inspector's, as with SwiftTerm).
    func foregroundActivity() async -> TerminalForegroundActivity {
        guard state == .running, let terminal else {
            return .idle
        }
        return await terminal.foregroundActivity(using: foregroundInspector)
    }

    /// The shell's folder as the process has it (libproc), whatever OSC 7 reported; `nil` while not running.
    func shellWorkingDirectory() async -> URL? {
        guard state == .running, let terminal else {
            return nil
        }
        return await terminal.shellWorkingDirectory(using: foregroundInspector)
    }

    /// The view redraws in the new colours, the find bar's card included; OSC 10/11/12 report them from now on.
    func apply(theme: TerminalTheme) {
        self.theme = theme
        gridView.findBarColors = theme.findBar
        apply(colors: TerminalRenderColors(theme: theme))
    }

    /// The view's zoom path: cells re-measured, grid recomputed, the PTY resized at once (a zoom step is one change,
    /// not a frame of an animation, so it is not coalesced).
    func apply(fontName: String, size: Double) {
        resizesAtOnce = true
        defer { resizesAtOnce = false }
        gridView.apply(fontName: fontName, size: size)
    }

    /// The user's cursor becomes the engine's default style (DECSCUSR 0 returns to it); a style the program chose
    /// stays. Blink and Reduce Motion are the view's (`TerminalCursorBlink`).
    func apply(cursor: TerminalCursorSetting) {
        engine.setDefaultCursorStyle(TerminalCursorStyleMapping.screenStyle(cursor))
    }
}

extension KiteTerminalSession {
    /// Connects the view's callbacks; each holds the session weakly.
    func wireView() {
        gridView.onInput = { [weak self] bytes in
            // The user's keys come first: a startup command typed after them would join them on one line.
            self?.startupCommandGate.cancel()
            self?.sendInput(bytes)
            self?.onUserInput?()
        }
        gridView.onSubmitKey = { [weak self] bytes in
            self?.noteSubmitKey(bytes)
        }
        gridView.onGridSizeChange = { [weak self] columns, rows in
            self?.gridDidChange(columns: columns, rows: rows)
        }
        resizeThrottle.send = { [weak self] grid in
            self?.applyWindowSize(grid)
        }
        gridView.onWake = { [weak self] in
            self?.applyHostChanges()
            self?.startupCommandGate.outputReceived()
        }
        // `sendInput` directly: a startup command is not the user typing, so `onUserInput` must not fire.
        startupCommandGate.onDeliver = { [weak self] bytes in
            self?.sendInput(bytes)
        }
        gridView.onEffectiveAppearanceChange = { [weak self] in
            self?.followAppearance()
        }
        // Step 50 W2, A8: drops and image pastes only while the shell runs; ⌃V only for Claude Code or Codex.
        gridView.transfer.isAccepting = { [weak self] in
            self?.state == .running
        }
        gridView.transfer.agentInForeground = { [weak self] in
            await self?.foregroundActivity().runsAIAgent ?? false
        }
        // CODEXNL: Shift-Return's bytes depend on the agent in the foreground at the key, read at once.
        gridView.foregroundAgent = { [weak self] in
            guard let self, state == .running else {
                return nil
            }
            return terminal?.foregroundAgent
        }
    }

    /// Writes input to the PTY. Input before the spawn returned is dropped (logged); a refused write
    /// (`pendingInputLimitReached`) is logged as an error. Bytes are never logged.
    func sendInput(_ bytes: [UInt8]) {
        guard let terminal else {
            logger.debug("Terminal input dropped: the shell has not started yet")
            return
        }
        do {
            try terminal.write(bytes)
        } catch {
            // The only failure is `.pendingInputLimitReached` (the bytes were not sent); never log the bytes.
            logger.error("Terminal input was not sent: too much input is waiting for the program")
        }
    }

    /// A new grid for the PTY (`TIOCSWINSZ`; the shell gets SIGWINCH), coalesced with the changes around it
    /// (`TerminalResizeThrottle`, A4), except during a zoom (`resizesAtOnce`). Never a grid from an empty frame, nor
    /// one before the spawn returned (the spawn sends the grid it finds). The size is clamped as the emulator clamps
    /// its own (`1 … TerminalLimits.maxColumns` × `maxRows`), so the program never draws for a width the screen does
    /// not have (SEC-08).
    func gridDidChange(columns: Int, rows: Int) {
        guard let grid = ptyGrid(columns: columns, rows: rows) else {
            return
        }
        if resizesAtOnce {
            resizeThrottle.sendNow(grid)
        } else {
            resizeThrottle.submit(grid)
        }
    }

    /// Sends the grid at once, past the coalescing (the spawn's first size), and tells the throttle the PTY has it.
    func applyGridNow(columns: Int, rows: Int) {
        guard let grid = ptyGrid(columns: columns, rows: rows) else {
            return
        }
        applyWindowSize(grid)
        resizeThrottle.noteSent(grid)
    }

    /// The clamped grid, or `nil` while there is nothing to resize (no frame, no PTY yet, or no longer running).
    private func ptyGrid(columns: Int, rows: Int) -> TerminalResizeGrid? {
        guard !gridView.bounds.isEmpty, terminal != nil, state == .running else {
            return nil
        }
        return TerminalResizeGrid(
            columns: min(max(columns, 1), TerminalLimits.maxColumns),
            rows: min(max(rows, 1), TerminalLimits.maxRows)
        )
    }

    private func applyWindowSize(_ grid: TerminalResizeGrid) {
        guard let terminal, state == .running else {
            return
        }
        let size = PTYWindowSize(rows: UInt16(clamping: grid.rows), columns: UInt16(clamping: grid.columns))
        do {
            try terminal.resize(size)
        } catch {
            // `PseudoTerminal.resize` already logged the call and errno; the next grid change tries again.
            logger.error("Terminal window size was not applied")
        }
    }

    /// The view's colours and the report colours. A colour-scheme report the change produced (DEC mode 2031 set and
    /// dark ↔ light flipped) goes to the PTY now, not with the next output; before the writer is attached it waits
    /// in the pump, after the session ended the closed writer drops it.
    private func apply(colors: TerminalRenderColors) {
        gridView.apply(colors: colors)
        engine.setReportColors(colors.reportColors)
        pump.sendReplies()
    }

    /// Without a theme, the system colours are resolved again for the view's new appearance.
    private func followAppearance() {
        guard theme == nil else {
            return
        }
        apply(colors: KiteSystemTerminalColors.renderColors(for: gridView.effectiveAppearance))
    }
}
