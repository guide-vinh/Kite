import Foundation

/// Median, 90th percentile and max of measured times (milliseconds).
public struct LatencyStats: Sendable, Equatable {
    public let count: Int
    public let median: Double
    public let p90: Double
    public let max: Double

    public init?(_ samples: [Double]) {
        guard !samples.isEmpty else { return nil }
        let sorted = samples.sorted()
        count = sorted.count
        median = Self.percentile(sorted, 0.5)
        p90 = Self.percentile(sorted, 0.9)
        max = sorted[sorted.count - 1]
    }

    /// Nearest-rank on a sorted array; the median of an even count is the mean of the two middle values.
    static func percentile(_ sorted: [Double], _ fraction: Double) -> Double {
        if fraction == 0.5, sorted.count % 2 == 0 {
            let upper = sorted.count / 2
            return (sorted[upper - 1] + sorted[upper]) / 2
        }
        let rank = Int((fraction * Double(sorted.count)).rounded(.up))
        return sorted[Swift.max(0, Swift.min(sorted.count - 1, rank - 1))]
    }

    public var text: String {
        String(format: "n=%d median %.1f ms, p90 %.1f ms, max %.1f ms", count, median, p90, max)
    }
}
