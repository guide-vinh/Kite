import Foundation

/// Limits of the background notification settings (Settings → Shell → Notifications, step 50 W4).
extension Limits {
    /// The long-command threshold's default, in seconds (brief 50-peer-5 item 2).
    static let terminalLongCommandDefaultSeconds = 30
    /// The threshold's range, in seconds: from a short build to ten minutes.
    static let terminalLongCommandSecondsRange = 10 ... 600
    /// Seconds added or removed by one click of the threshold stepper.
    static let terminalLongCommandStepperStep = 10
}

/// Limits of the jump to a terminal tab (`FocusJumpTimer`).
extension Limits {
    /// Seconds after which a timed jump whose terminal never took the keyboard is logged as not focused.
    static let focusJumpTimeout: TimeInterval = 2
}
