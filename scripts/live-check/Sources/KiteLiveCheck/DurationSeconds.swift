import Foundation

extension Duration {
    /// The duration in seconds, for APIs that take a `TimeInterval`.
    var timeInterval: TimeInterval {
        let parts = components
        return TimeInterval(parts.seconds) + TimeInterval(parts.attoseconds) / Self.attosecondsPerSecond
    }

    private static let attosecondsPerSecond: TimeInterval = 1e18
}
