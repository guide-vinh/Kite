import Foundation
import Testing

/// Run count, statistics and the grep-able `KITE-TERM-PERF` lines of the own-terminal performance suites (brief T17,
/// ADR 0031 D10). Opt-in with `KITE_PERF_TESTS=1` (`make perf-terminal`). Only numbers and metric names are printed:
/// never terminal content, environment values or paths (CLAUDE.md §6).
enum TermPerfReport {
    static let isEnabled = ProcessInfo.processInfo.environment["KITE_PERF_TESTS"] != nil
    static let disabledComment: Comment = "set KITE_PERF_TESTS=1 to run"
    static let prefix = "KITE-TERM-PERF"
    /// Runs per metric (Supervisor charter: 3 runs, min / median / max).
    static let runs = 3
    /// One megabyte for throughput numbers: 10^6 bytes.
    static let bytesPerMegabyte = 1_000_000.0
    static let bytesPerMebibyte = 1_048_576.0
    private static let millisecondsPerSecond = 1000.0
    private static let attosecondsPerMillisecond = 1e15
    private static let percentile99 = 0.99
    private static let percent = 100.0

    /// One run's line: `KITE-TERM-PERF <metric> run=<n> <name>=<value> …`.
    static func run(_ metric: String, run: Int, _ fields: [(String, Double)]) {
        let values = fields.map { "\($0.0)=\(format($0.1))" }.joined(separator: " ")
        print("\(prefix) \(metric) run=\(run) \(values)")
    }

    /// The summary line over the runs: min, median and max of `values`.
    static func summary(_ metric: String, unit: String, values: [Double], note: String) {
        let sorted = values.sorted()
        guard let minimum = sorted.first, let maximum = sorted.last else {
            print("\(prefix) \(metric) summary none (\(note))")
            return
        }
        print(
            "\(prefix) \(metric) summary min=\(format(minimum)) median=\(format(median(sorted))) "
                + "max=\(format(maximum)) unit=\(unit) (\(note))"
        )
    }

    /// One line per thread group of an idle window (round B4): `KITE-TERM-PERF <metric> run=<n> window=<window>
    /// thread=<name> threads=<count> cpu-ms=<ms> pct=<%>`; groups below `minimumMilliseconds` are left out.
    static func threads(
        _ metric: String, run: Int, window: String, _ uses: [TermPerfThreadTimes.Use], wall: Double,
        minimumMilliseconds: Double
    ) {
        for use in uses where use.seconds * millisecondsPerSecond >= minimumMilliseconds {
            let name = use.name.replacingOccurrences(of: " ", with: "_")
            let milliseconds = use.seconds * millisecondsPerSecond
            print(
                "\(prefix) \(metric) run=\(run) window=\(window) thread=\(name) threads=\(use.threads) "
                    + "cpu-ms=\(format(milliseconds)) pct=\(format(use.seconds / wall * percent))"
            )
        }
    }

    /// A line for something that could not be measured, with the reason (no content).
    static func notMeasured(_ metric: String, reason: String) {
        print("\(prefix) \(metric) not-measured (\(reason))")
    }

    static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        return sorted.isEmpty ? 0 : sorted[sorted.count / 2]
    }

    /// The nearest-rank 99th percentile.
    static func p99(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        guard !sorted.isEmpty else {
            return 0
        }
        let rank = Int((Double(sorted.count) * percentile99).rounded(.up))
        return sorted[min(max(rank - 1, 0), sorted.count - 1)]
    }

    static func milliseconds(_ duration: Duration) -> Double {
        let (seconds, attoseconds) = duration.components
        return Double(seconds) * millisecondsPerSecond + Double(attoseconds) / attosecondsPerMillisecond
    }

    static func seconds(_ duration: Duration) -> Double {
        milliseconds(duration) / millisecondsPerSecond
    }

    private static func format(_ value: Double) -> String {
        String(format: "%.3f", value)
    }
}
