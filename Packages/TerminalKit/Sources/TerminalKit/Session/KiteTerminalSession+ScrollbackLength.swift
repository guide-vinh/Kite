import Observation

/// The Settings scrollback length on Kite's own terminal, followed while the tab runs as on SwiftTerm
/// (`SwiftTermSession.followScrollback`, brief KE-C item 3): a lower length drops the oldest lines now, a higher
/// one keeps every line.
extension KiteTerminalSession {
    /// Applies `length` now and again after every change, for as long as this session lives.
    func followScrollback(_ length: TerminalScrollbackLength) {
        engine.setScrollbackLines(length.lines)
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

    /// The scrollback lines the engine keeps now.
    var scrollbackLineLimit: Int {
        engine.scrollbackLineCap
    }
}
