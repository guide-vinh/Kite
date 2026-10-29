import Foundation

extension Duration {
    private static let attosecondsPerSecond = 1e18

    /// The duration in seconds, for CoreServices/Dispatch APIs that take a `TimeInterval`.
    var timeInterval: TimeInterval {
        let parts = components
        return TimeInterval(parts.seconds) + TimeInterval(parts.attoseconds) / Self.attosecondsPerSecond
    }
}
