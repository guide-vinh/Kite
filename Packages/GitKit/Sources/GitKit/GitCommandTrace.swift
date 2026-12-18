import os

/// The level of the per-command start and end lines (`GitCommandRunner`): notice in Debug builds, so the hosted live
/// checks can read them back with `log show` (GITSTATUSHANG); debug otherwise. The lines name the subcommand, the exit
/// status and the time only — never a path, an argument, the environment or output.
enum GitCommandTrace {
    #if DEBUG
        static let level = OSLogType.default
    #else
        static let level = OSLogType.debug
    #endif
    static let millisecondsPerSecond = 1000.0
    static let attosecondsPerMillisecond = 1e15

    static func milliseconds(_ duration: Duration) -> Double {
        let (seconds, attoseconds) = duration.components
        return Double(seconds) * millisecondsPerSecond + Double(attoseconds) / attosecondsPerMillisecond
    }
}
