extension Duration {
    private static let millisecondsPerSecond = 1000.0
    private static let attosecondsPerMillisecond = 1e15

    /// The duration in milliseconds, for timing log lines.
    var inMilliseconds: Double {
        let (seconds, attoseconds) = components
        return Double(seconds) * Self.millisecondsPerSecond + Double(attoseconds) / Self.attosecondsPerMillisecond
    }
}
