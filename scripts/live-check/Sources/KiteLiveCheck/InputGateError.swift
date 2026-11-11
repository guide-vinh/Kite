import Foundation

/// Why `InputGate` refused or failed to send an input event.
enum InputGateError: Error, LocalizedError {
    /// The copy was not frontmost: the check fails ("focus lost"), never retried blindly.
    case focusLost(String)
    /// Focus was lost `Limits.maxFocusLosses` times: the run stops.
    case runAborted(String)
    /// The element belongs to another process than the copy's PID.
    case elementNotInCopy(String)
    case accessibilityFailed(action: String, code: Int32)
    case eventCreationFailed(String)
    case menuItemNotFound([String])

    var errorDescription: String? {
        switch self {
        case let .focusLost(reason): reason
        case let .runAborted(reason): "run aborted: \(reason)"
        case let .elementNotInCopy(detail): "refusing: element is not in the copy (\(detail))"
        case let .accessibilityFailed(action, code): "\(action) failed (AXError \(code))"
        case let .eventCreationFailed(detail): "could not create the event: \(detail)"
        case let .menuItemNotFound(path): "menu item not found: \(path.joined(separator: " > "))"
        }
    }
}
