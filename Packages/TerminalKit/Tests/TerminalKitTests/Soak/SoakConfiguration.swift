import Foundation
import Testing

/// Settings of the long-running output soak (G10, `make soak-terminal`): four generated streams fed through the Kite
/// engine at once for hours. Off unless `KITE_SOAK_SECONDS` is set, so neither `make test`, `make perf-terminal` nor
/// the gate ever runs it. Only numbers and metric names are printed: never terminal content (CLAUDE.md §6).
enum SoakConfiguration {
    static let secondsVariable = "KITE_SOAK_SECONDS"
    static let sampleSecondsVariable = "KITE_SOAK_SAMPLE_SECONDS"
    static let disabledComment: Comment = "set KITE_SOAK_SECONDS=<seconds> to run (make soak-terminal)"
    static let isEnabled = duration != nil

    /// Every stream's grid, the size `TermPerfSessionHost` gives the other end-to-end suites.
    static let columns = 120
    static let rows = 40
    /// A main-thread gap above this is counted: 50 ms is the longest engine-lock hold ADR 0031 D10 allows, and three
    /// frames at 60 Hz.
    static let gapThreshold: Duration = .milliseconds(50)
    /// How often the main-thread heartbeat fires (as `TermPerfHeartbeat`).
    static let heartbeatInterval: Duration = .milliseconds(10)
    /// How many of the worst gaps the report lists.
    static let worstGapsKept = 20
    static let defaultSampleSeconds = 60
    /// The App's restore caps (`Limits.maxRestoredScrollbackLines` / `maxRestoredScrollbackBytes`): TerminalKit's
    /// tests cannot import the App target, so the values are repeated here.
    static let restoreMaxLines = 2000
    static let restoreMaxBytes = 256 * 1024
    /// How often the run checks that the feeders have stopped.
    static let stopCheckInterval: Duration = .milliseconds(20)
    /// Lets the main queue drain released views before the last footprint read (as `EngineMemoryPerformanceTests`).
    static let drainPause: Duration = .milliseconds(500)

    /// How long the soak runs, from `KITE_SOAK_SECONDS`; nil when unset or not a positive number.
    static var duration: Duration? {
        seconds(of: secondsVariable).map { .seconds($0) }
    }

    /// Time between two samples, from `KITE_SOAK_SAMPLE_SECONDS` (default `defaultSampleSeconds`).
    static var sampleInterval: Duration {
        .seconds(seconds(of: sampleSecondsVariable) ?? defaultSampleSeconds)
    }

    private static func seconds(of variable: String) -> Int? {
        guard let text = ProcessInfo.processInfo.environment[variable], let value = Int(text), value > 0 else {
            return nil
        }
        return value
    }
}
