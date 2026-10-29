import CoreKit
import Foundation

/// The localized sentence describing how a terminal tab's shell ended.
enum TerminalExitText {
    static func message(for status: TerminalExitStatus) -> String {
        switch status {
        case let .exited(code):
            String(localized: "terminal.exit.code \(Int(code))", table: "Terminal")
        case let .signaled(signal):
            String(localized: "terminal.exit.signal \(Int(signal))", table: "Terminal")
        case .unknown:
            String(localized: "terminal.exit.unknown", table: "Terminal")
        }
    }
}
