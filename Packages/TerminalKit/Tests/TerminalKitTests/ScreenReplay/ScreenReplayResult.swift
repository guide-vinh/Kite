/// What one screen replay produced (`ScreenReplayRunner`).
struct ScreenReplayResult: Equatable {
    /// Snapshots right before each resize, then the final one.
    var snapshots: [String] = []
    /// Every reply byte, in order.
    var replies: [UInt8] = []
    var unhandledSequenceCount = 0
    var ignoredSequenceCount = 0
}
