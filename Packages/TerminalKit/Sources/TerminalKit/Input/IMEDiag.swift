import os

/// TELEX2 diagnostic build only (never merged): logs the input method's calls in public.
enum IMEDiag {
    static let logger = Logger(subsystem: "kite.imediag", category: "ime")
    static func log(_ line: String) {
        logger.notice("\(line, privacy: .public)")
    }
}
