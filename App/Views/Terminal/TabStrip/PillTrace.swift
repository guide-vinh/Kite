import Foundation
import os

/// DIAGNOSTIC ONLY (gate branches, never merged): the terminal strip's hover freeze and pill widths, as "PILLTRACE"
/// lines.
enum PillTrace {
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "kite", category: "PILLTRACE")

    static func log(_ event: String) {
        let time = String(format: "%.3f", ProcessInfo.processInfo.systemUptime)
        logger.notice("PILLTRACE t=\(time, privacy: .public) \(event, privacy: .public)")
    }
}
