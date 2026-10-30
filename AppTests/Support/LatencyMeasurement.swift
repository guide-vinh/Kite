import Foundation
@testable import Kite

/// Time from a file operation until the tree and the git panel each reflect it.
struct LatencyMeasurement {
    /// Acceptance budget: a change must show in both the tree and the git panel within this time.
    static let budget: Duration = .seconds(1)
    /// Interval between two checks of the view models.
    static let pollInterval: Duration = .milliseconds(2)

    let operation: String
    let run: Int
    let tree: Duration?
    let git: Duration?

    /// The later of the two, or `nil` if either never happened.
    var both: Duration? {
        guard let tree, let git else { return nil }
        return max(tree, git)
    }

    var line: String {
        "KITE-LATENCY op=\(operation) run=\(run) tree=\(Self.format(tree)) git=\(Self.format(git)) both=\(Self.format(both))"
    }

    /// Performs `action`, then polls on the main actor until both conditions hold or `timeout` passes.
    @MainActor
    static func measure(
        operation: String,
        run: Int,
        timeout: Duration,
        action: () throws -> Void,
        tree treeDone: @MainActor () -> Bool,
        git gitDone: @MainActor () -> Bool
    ) async throws -> LatencyMeasurement {
        let clock = ContinuousClock()
        let start = clock.now
        try action()
        var tree: Duration?
        var git: Duration?
        while tree == nil || git == nil, clock.now - start < timeout {
            if tree == nil, treeDone() {
                tree = clock.now - start
            }
            if git == nil, gitDone() {
                git = clock.now - start
            }
            try await Task.sleep(for: pollInterval)
        }
        return LatencyMeasurement(operation: operation, run: run, tree: tree, git: git)
    }

    /// "KITE-LATENCY summary": min / median / max of the measurements' `both` values (timeouts left out).
    static func summary(of measurements: [LatencyMeasurement]) -> String {
        let sorted = measurements.compactMap(\.both).sorted()
        guard let first = sorted.first, let last = sorted.last else {
            return "KITE-LATENCY summary: no measurement finished"
        }
        let median = sorted[sorted.count / 2]
        return "KITE-LATENCY summary n=\(sorted.count) min=\(format(first)) median=\(format(median)) max=\(format(last))"
    }

    private static func format(_ duration: Duration?) -> String {
        guard let duration else { return "timeout" }
        return String(format: "%.1fms", duration.inMilliseconds)
    }
}
