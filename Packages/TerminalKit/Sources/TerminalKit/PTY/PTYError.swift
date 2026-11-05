import Darwin
import Foundation

/// Failures of the PTY and spawn layer. Each case carries what is needed to diagnose it: the failing Darwin call and
/// its `errno` (for a step inside `kite_pty_spawn`, the `errno` the child or parent reported for that step).
///
/// Internal: the session layer (round B) maps these to CoreKit's localized `TerminalError` before anything reaches
/// the UI. The description therefore uses only the call name and the system's own (localized) `strerror` text.
enum PTYError: Error, LocalizedError, Equatable, Sendable {
    /// A Darwin call failed. `call` is its name (e.g. `"execve"`), `code` the `errno` value.
    case callFailed(call: String, code: Int32)
    /// An argument, environment entry or path contains a NUL byte, so it cannot be passed as a C string.
    case embeddedNUL

    var errorDescription: String? {
        switch self {
        case let .callFailed(call, code):
            "\(call): \(Self.systemMessage(for: code))"
        case .embeddedNUL:
            Self.systemMessage(for: EINVAL)
        }
    }

    /// The system's message for an error number (`strerror`).
    private static func systemMessage(for code: Int32) -> String {
        String(cString: strerror(code))
    }
}
