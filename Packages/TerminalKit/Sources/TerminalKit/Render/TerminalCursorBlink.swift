/// The cursor blink state machine (TE-REN-09), pure: the view feeds it the conditions and timer ticks and asks
/// whether to draw the cursor and whether the blink timer should run.
///
/// Blinking runs only while the style blinks, Reduce Motion is off, the view has focus (its window is key and it is
/// the window's first responder) and the cursor is visible. Whenever it is not running the cursor is drawn steadily;
/// output and any condition change restart the "on" phase. Without focus the cursor is drawn hollow (L3).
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

    /// The view is its window's first responder (the view sets it at every focus update; true until the first).
    var isFirstResponder = true {
        didSet { restartIfChanged(oldValue != isFirstResponder) }
    }

    var isCursorVisible = true {
        didSet { restartIfChanged(oldValue != isCursorVisible) }
    }

    /// In the "on" half of a blink period.
    private(set) var isPhaseOn = true

    /// Typing goes to this view: its window is key and it is the window's first responder.
    var isFocused: Bool {
        isWindowKey && isFirstResponder
    }

    /// The blink timer should run.
    var isRunning: Bool {
        isStyleBlinking && !isReduceMotionOn && isFocused && isCursorVisible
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
