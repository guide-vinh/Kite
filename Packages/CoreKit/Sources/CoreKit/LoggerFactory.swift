import os

/// Creates `os.Logger` instances that share one subsystem.
///
/// Built once in the composition root (subsystem from `Bundle.main.bundleIdentifier`)
/// and injected into services. Never log file contents, environment variables or secrets.
public struct LoggerFactory: Sendable {
    public let subsystem: String

    public init(subsystem: String) {
        self.subsystem = subsystem
    }

    public func logger(for category: LogCategory) -> Logger {
        Logger(subsystem: subsystem, category: category.name)
    }
}
