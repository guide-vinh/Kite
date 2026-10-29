import CoreKit

/// Decodes a raw `waitpid` status word (what SwiftTerm v1.19.0 passes as `exitCode`).
///
/// Same bit layout as the `WIFEXITED` / `WEXITSTATUS` / `WTERMSIG` macros, which Swift cannot import.
enum WaitStatus {
    /// Low 7 bits: terminating signal, 0 for a normal exit.
    static let signalMask: Int32 = 0x7F
    /// Low 7 bits equal to this mean "stopped", not terminated.
    static let stoppedMarker: Int32 = 0x7F
    /// The exit code lives in bits 8–15.
    static let exitCodeShift: Int32 = 8
    static let exitCodeMask: Int32 = 0xFF

    /// `nil` (SwiftTerm reported no status) and stopped states map to `.unknown`.
    static func decode(_ rawStatus: Int32?) -> TerminalExitStatus {
        guard let rawStatus else {
            return .unknown
        }
        let signal = rawStatus & signalMask
        if signal == 0 {
            return .exited((rawStatus >> exitCodeShift) & exitCodeMask)
        }
        if signal == stoppedMarker {
            return .unknown
        }
        return .signaled(signal)
    }
}
