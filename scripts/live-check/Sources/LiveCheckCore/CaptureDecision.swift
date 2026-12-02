import Foundation

/// What `CaptureGuard` decided before a screenshot of the copy's window (brief HARNESS3 item 1).
public enum CaptureDecision: Sendable, Equatable {
    /// The copy is frontmost and the window is on screen: capture that window by its id.
    case capture
    /// Nothing is captured; the reason is logged and noted on the result line.
    case skip(String)
}
