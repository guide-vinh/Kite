import Foundation

/// The mouse events a program asked for (xterm `ctlseqs` "Mouse Tracking"), TE-SEQ-15.
public enum MouseTrackingMode: Sendable, Equatable {
    /// No mouse reports.
    case off
    /// DEC private mode 1000: presses and releases.
    case normal
    /// DEC private mode 1002: presses, releases and motion while a button is down.
    case buttonEvent
    /// DEC private mode 1003: presses, releases and all motion.
    case anyEvent
}
