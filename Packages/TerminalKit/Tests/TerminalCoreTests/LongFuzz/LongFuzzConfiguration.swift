import Foundation

/// Settings of the long fuzz run (`make fuzz-terminal`, brief T18 A). Opt-in: the run happens only when
/// `KITE_FUZZ_SECONDS` is set; one input is replayed when `KITE_FUZZ_REPLAY=<family>:<index>` is set.
enum LongFuzzConfiguration {
    static let secondsVariable = "KITE_FUZZ_SECONDS"
    static let replayVariable = "KITE_FUZZ_REPLAY"
    /// Separates the family from the index in `KITE_FUZZ_REPLAY`.
    static let replaySeparator: Character = ":"

    /// An input that takes longer than this is a hang: it fails the run with its family, seed and index; the
    /// watchdog also reports an input still running after this long and stops the run.
    ///
    /// Measured in the optimized build `make fuzz-terminal` uses (report T18 round 1, 8 workers, 60 s, 1.2 million
    /// inputs): p99 at most 4.1 ms in every family, the slowest input 9.1 ms (scrollback). Two seconds is about 500
    /// times the p99 and 200 times the slowest input, so a slower or loaded machine (or a debug build, roughly 10 times
    /// slower) does not report a false hang, while a real infinite loop is still caught within seconds.
    static let hangThreshold: Duration = .seconds(2)
    /// How often the watchdog looks at the inputs in flight.
    static let watchdogInterval: Duration = .milliseconds(100)
    /// How often a `KITE-FUZZ-PROGRESS` line is printed during a long run.
    static let progressInterval: Duration = .seconds(30)
    /// Most worker threads; each owns the indices `i ≡ worker (mod workers)` of every family.
    static let maxWorkers = 8

    /// The run length from `KITE_FUZZ_SECONDS` (a positive number), or `nil`: the long run is skipped.
    static var duration: Duration? {
        guard let text = ProcessInfo.processInfo.environment[secondsVariable], let seconds = Double(text),
              seconds > 0
        else {
            return nil
        }
        return .milliseconds(Int64(seconds * Double(millisecondsPerSecond)))
    }

    /// The input named by `KITE_FUZZ_REPLAY`, or `nil`.
    static var replay: (family: LongFuzzFamily, index: Int)? {
        ProcessInfo.processInfo.environment[replayVariable].flatMap(parseReplay)
    }

    /// `<family>:<index>` → the family and index, or `nil` when either part is not valid.
    static func parseReplay(_ text: String) -> (family: LongFuzzFamily, index: Int)? {
        let parts = text.split(separator: replaySeparator, maxSplits: 1)
        guard parts.count == 2, let family = LongFuzzFamily(rawValue: String(parts[0])),
              let index = Int(parts[1]), index >= 0
        else {
            return nil
        }
        return (family, index)
    }

    /// One worker per core, at most `maxWorkers`.
    static var workerCount: Int {
        min(max(ProcessInfo.processInfo.activeProcessorCount, 1), maxWorkers)
    }

    static let millisecondsPerSecond = 1000
}
