import CoreKit
import Foundation

/// The localized sentence describing how a terminal tab's shell ended.
public enum TerminalExitText {
    /// The sentence for `status`: the exit code, the signal, or an unknown end.
    public static func message(for status: TerminalExitStatus) -> String {
        switch status {
        case let .exited(code):
            String(localized: "terminal.exit.code \(Int(code))", table: "TerminalUI", bundle: .module)
        case let .signaled(signal):
            String(localized: "terminal.exit.signal \(Int(signal))", table: "TerminalUI", bundle: .module)
        case .unknown:
            String(localized: "terminal.exit.unknown", table: "TerminalUI", bundle: .module)
        }
    }
}
