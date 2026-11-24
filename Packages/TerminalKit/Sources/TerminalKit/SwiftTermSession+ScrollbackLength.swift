import Observation

/// The Settings scrollback length on the SwiftTerm engine. Without it SwiftTerm keeps its own default of 500 lines
/// (`TerminalOptions.default.scrollback`), whatever Settings says (step 50 X1b, defect 1).
extension SwiftTermSession {
    /// Applies `length` now and again after every change, for as long as this session lives.
    func followScrollback(_ length: TerminalScrollbackLength) {
        applyScrollback(lines: length.lines)
        withObservationTracking {
            _ = length.lines
        } onChange: { [weak self, weak length] in
            Task { @MainActor [weak self, weak length] in
                guard let self, let length else {
                    return
                }
                followScrollback(length)
            }
        }
    }

    /// The scrollback lines SwiftTerm keeps now.
    var scrollbackLineLimit: Int {
        terminalView.getTerminal().options.scrollback
    }

    private func applyScrollback(lines: Int) {
        let terminal = terminalView.getTerminal()
        guard terminal.options.scrollback != lines else {
            return
        }
        terminal.changeScrollback(lines)
    }
}
