/// Limits of a project window's full-screen restore (MAXRESTORE, `FullScreenRestorer`).
extension Limits {
    /// Looks for the restored window on screen before giving up (`Timing.fullScreenRestoreRetry` apart: five seconds).
    static let fullScreenRestoreAttempts = 50
}
