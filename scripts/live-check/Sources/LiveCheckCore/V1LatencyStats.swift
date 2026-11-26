import Foundation

/// Min / median / max of measured latencies, in milliseconds, and whether every one is under a bound.
public struct V1LatencyStats: Sendable, Equatable {
    public let milliseconds: [Double]

    public init(milliseconds: [Double]) {
        self.milliseconds = milliseconds
    }

    public init(_ durations: [Duration]) {
        milliseconds = durations.map(Self.milliseconds)
    }

    public var minimum: Double? {
        milliseconds.min()
    }

    public var maximum: Double? {
        milliseconds.max()
    }

    /// The middle value; the mean of the two middle values for an even count.
    public var median: Double? {
        let sorted = milliseconds.sorted()
        guard !sorted.isEmpty else { return nil }
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    /// `false` when empty: no measurement is never a pass.
    public func allUnder(_ bound: Duration) -> Bool {
        guard let maximum else { return false }
        return maximum < Self.milliseconds(bound)
    }

    /// `n 5, min 12.3 ms, median 20.0 ms, max 41.7 ms`.
    public var summary: String {
        guard let minimum, let median, let maximum else { return "n 0" }
        return "n \(milliseconds.count), min \(Self.text(minimum)) ms, median \(Self.text(median)) ms, "
            + "max \(Self.text(maximum)) ms"
    }

    public static func milliseconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) * millisecondsPerSecond + Double(parts.attoseconds) / attosecondsPerMillisecond
    }

    public static func text(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "en_US_POSIX")))
    }

    private static let millisecondsPerSecond = 1000.0
    private static let attosecondsPerMillisecond = 1e15
}
