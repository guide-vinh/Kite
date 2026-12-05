/// Durations of a project window's full-screen restore (MAXRESTORE, `FullScreenRestorer`).
extension Timing {
    /// Between two looks for the restored window on screen: it is ordered in after its first SwiftUI layout.
    static let fullScreenRestoreRetry: Duration = .milliseconds(100)
}
