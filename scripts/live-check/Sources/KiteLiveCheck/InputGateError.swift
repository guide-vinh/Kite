import Foundation
import LiveCheckCore

/// Why `InputGate` refused or failed to send an input event.
enum InputGateError: Error, LocalizedError {
    /// The copy was not frontmost (a loss counted): the run waits for the copy to be frontmost again
    /// (`FocusWaiter`), relaunches it fresh and runs the check again from its start (brief LC2-p5).
    case focusLost(String)
    /// The screen is locked (brief LC2-p5): no loss is counted; the run pauses and runs the check again.
    case screenLocked
    /// Focus was lost `Limits.maxFocusLosses` times: the run stops.
    case runAborted(String)
    /// Focus-safe mode (brief LC4): the copy is not frontmost, so no input is sent and no loss is counted; the check is
    /// QUEUED, "waiting for focus", and runs again from its start once the copy is frontmost.
    case needsFocus(String)
    /// The element belongs to another process than the copy's PID.
    case elementNotInCopy(String)
    case accessibilityFailed(action: String, code: Int32)
    case eventCreationFailed(String)
    case menuItemNotFound([String])
    /// Background mode (LIVEFREE): the step has no route while the person uses the Mac (`BackgroundInput`); the
    /// check is NOT RUN with this reason.
    case needsIdle(String)
    /// Background mode: the copy's command channel did not answer in time.
    case hookNoReply(Duration)
    /// A real-pointer drag (`pointerDrag`) found the cursor somewhere it did not put it: someone took the mouse.
    case pointerTaken(String)

    var errorDescription: String? {
        switch self {
        case let .focusLost(reason): reason
        case .screenLocked: SessionLockState.lockedReason
        case let .runAborted(reason): "run aborted: \(reason)"
        case let .needsFocus(reason): reason
        case let .elementNotInCopy(detail): "refusing: element is not in the copy (\(detail))"
        case let .accessibilityFailed(action, code): "\(action) failed (AXError \(code))"
        case let .eventCreationFailed(detail): "could not create the event: \(detail)"
        case let .menuItemNotFound(path): "menu item not found: \(path.joined(separator: " > "))"
        case let .needsIdle(reason): reason
        case let .hookNoReply(wait): "the copy's command channel did not answer within \(wait) (a Debug build "
            + "launched with \(CopyHook.launchArgument) is needed)"
        case let .pointerTaken(detail): "the pointer drag stopped: \(detail)"
        }
    }
}
