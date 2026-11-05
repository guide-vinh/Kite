/// Synchronized output (DEC private mode 2026, TE-REN-06 / TE-SEQ-19): while a program draws a frame, the view does
/// not publish what it has drawn so far — but never for longer than `timeout`, so a program that forgets to reset
/// the mode cannot freeze the screen.
///
/// A hold starts at the first frame step that sees the mode set. When `timeout` has passed the frame is published
/// and, if the mode is still set, the next step starts a new hold; so no frame is ever held longer than `timeout`.
struct TerminalSynchronizedOutputHold {
    let timeout: Duration
    /// When the current hold started; `nil` when nothing is held.
    private(set) var holdStart: ContinuousClock.Instant?

    init(timeout: Duration = TerminalKitTiming.synchronizedOutputTimeout) {
        self.timeout = timeout
    }

    /// True when the frame due `now` must not be published yet.
    mutating func holds(isSynchronized: Bool, now: ContinuousClock.Instant) -> Bool {
        guard isSynchronized else {
            holdStart = nil
            return false
        }
        guard let start = holdStart else {
            holdStart = now
            return true
        }
        if now - start >= timeout {
            holdStart = nil
            return false
        }
        return true
    }
}
