import Foundation

/// One reading of the soak (G10): the process, the main thread since the previous reading, and each stream.
struct SoakSample {
    struct Stream {
        var kind: SoakFixture.Kind
        var fedBytes: Int
        var scrollbackLines: Int
        var scrollbackLineCap: Int
        var scrollbackBytes: Int
        var scrollbackByteCap: Int
        /// The restore text the App would save now (`scrollbackText` with the App's caps), in UTF-8 bytes.
        var restoreTextBytes: Int
        /// The saved restore file (`TerminalScrollbackStore.save`, header included).
        var restoreFileBytes: Int
        /// From the call to `scrollbackText` to its text, on the main actor's clock.
        var restoreBuild: Duration
        /// The longest frame this session's view took and drew since the previous reading.
        var longestFrame: Duration
    }

    var elapsed: Duration
    var footprintBytes: UInt64
    var gaps: SoakGapRecorder.Interval
    var frames: SoakFrameDriver.Interval
    var streams: [Stream]
}
