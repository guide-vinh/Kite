/// What the long fuzz run measured for one family: inputs run, time spent in them, the slowest input, and a
/// power-of-two histogram of input times (bucket `b` counts inputs of `2^(b-1) …< 2^b` microseconds) for the p99.
struct LongFuzzFamilyStats: Sendable, Equatable {
    private static let bucketCount = 40
    private static let percentile = 0.99

    private(set) var iterations = 0
    private(set) var busyTime: Duration = .zero
    private(set) var maxTime: Duration = .zero
    private var buckets = [Int](repeating: 0, count: bucketCount)

    mutating func record(_ time: Duration) {
        iterations += 1
        busyTime += time
        maxTime = max(maxTime, time)
        let micros = max(Self.microseconds(time), 0)
        let bucket = min(Int.bitWidth - micros.leadingZeroBitCount, Self.bucketCount - 1)
        buckets[bucket] += 1
    }

    /// An upper bound of the 99th percentile input time in milliseconds (the top of its histogram bucket).
    var p99Milliseconds: Double {
        let target = Int((Double(iterations) * Self.percentile).rounded(.up))
        var seen = 0
        for (bucket, count) in buckets.enumerated() {
            seen += count
            if seen >= target, count > 0 {
                return Double(1 << bucket) / Self.microsecondsPerMillisecond
            }
        }
        return 0
    }

    var maxMilliseconds: Double {
        Double(Self.microseconds(maxTime)) / Self.microsecondsPerMillisecond
    }

    var busySeconds: Double {
        Double(Self.microseconds(busyTime)) / Self.microsecondsPerSecond
    }

    private static let microsecondsPerMillisecond = 1000.0
    private static let microsecondsPerSecond = 1_000_000.0
    private static let attosecondsPerMicrosecond: Int64 = 1_000_000_000_000

    static func microseconds(_ time: Duration) -> Int {
        let parts = time.components
        return Int(parts.seconds) * Int(microsecondsPerSecond) + Int(parts.attoseconds / attosecondsPerMicrosecond)
    }
}
