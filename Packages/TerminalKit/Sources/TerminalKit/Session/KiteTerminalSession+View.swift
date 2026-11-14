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

    /// The view's zoom path: cells re-measured, grid recomputed, the PTY resized.
    func apply(fontName: String, size: Double) {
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
        gridView.onGridSizeChange = { [weak self] columns, rows in
            self?.gridDidChange(columns: columns, rows: rows)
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

    /// Sends a new grid to the PTY (`TIOCSWINSZ`; the shell gets SIGWINCH). Never a grid from an empty frame. The
    /// size is clamped as the emulator clamps its own (`1 … TerminalLimits.maxColumns` × `maxRows`), so the program
    /// never draws for a width the screen does not have (SEC-08).
    func gridDidChange(columns: Int, rows: Int) {
        guard !gridView.bounds.isEmpty, let terminal else {
            return
        }
        let columns = min(max(columns, 1), TerminalLimits.maxColumns)
        let rows = min(max(rows, 1), TerminalLimits.maxRows)
        do {
            try terminal.resize(PTYWindowSize(rows: UInt16(clamping: rows), columns: UInt16(clamping: columns)))
        } catch {
            // `PseudoTerminal.resize` already logged the call and errno; the next grid change tries again.
            logger.error("Terminal window size was not applied")
        }
    }

    private func apply(colors: TerminalRenderColors) {
        gridView.apply(colors: colors)
        engine.setReportColors(colors.reportColors)
    }

    /// Without a theme, the system colours are resolved again for the view's new appearance.
    private func followAppearance() {
        guard theme == nil else {
            return
        }
        apply(colors: KiteSystemTerminalColors.renderColors(for: gridView.effectiveAppearance))
    }
}
