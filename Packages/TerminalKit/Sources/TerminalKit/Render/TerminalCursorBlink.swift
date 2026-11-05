/// The cursor blink state machine (TE-REN-09), pure: the view feeds it the conditions and timer ticks and asks
/// whether to draw the cursor and whether the blink timer should run.
///
/// Blinking runs only while the style blinks, Reduce Motion is off, the window is key and the cursor is visible.
/// Whenever it is not running the cursor is drawn steadily; output and any condition change restart the "on" phase.
struct TerminalCursorBlink: Sendable, Equatable {
    var isStyleBlinking = false {
        didSet { restartIfChanged(oldValue != isStyleBlinking) }
    }

    var isReduceMotionOn = false {
        didSet { restartIfChanged(oldValue != isReduceMotionOn) }
    }

    var isWindowKey = false {
        didSet { restartIfChanged(oldValue != isWindowKey) }
    }

    var isCursorVisible = true {
        didSet { restartIfChanged(oldValue != isCursorVisible) }
    }

    /// In the "on" half of a blink period.
    private(set) var isPhaseOn = true

    /// The blink timer should run.
    var isRunning: Bool {
        isStyleBlinking && !isReduceMotionOn && isWindowKey && isCursorVisible
    }

    /// The cursor is drawn now (DECTCEM on, and not in the "off" half of a running blink).
    var isCursorDrawn: Bool {
        isCursorVisible && (!isRunning || isPhaseOn)
    }

    /// A timer tick: flips the phase while running; returns true when what is drawn changed.
    mutating func tick() -> Bool {
        guard isRunning else {
            return false
        }
        isPhaseOn.toggle()
        return true
    }

    /// Output arrived: the cursor shows at once and a new period starts. Returns true when what is drawn changed.
    mutating func resetOnOutput() -> Bool {
        let wasOff = !isPhaseOn
        isPhaseOn = true
        return wasOff && isRunning
    }

    private mutating func restartIfChanged(_ changed: Bool) {
        if changed {
            isPhaseOn = true
        }
    }
}
