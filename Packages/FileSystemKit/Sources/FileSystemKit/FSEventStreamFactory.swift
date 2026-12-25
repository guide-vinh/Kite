import CoreServices
import Foundation

/// Creates and starts FSEventStreams whose callback forwards raw events into a `RawEventSink`.
///
/// `kFSEventStreamCreateFlagWatchRoot` is kept (ADR 2026-11-26, LC6): it reports a move, rename or deletion of the
/// project folder or of one of its parents (`RootChanged`, so the tree lists again and shows that the folder is gone).
/// It makes `FSEventStreamCreate` open the root and every parent, which blocks for as long as the kernel holds that
/// `open()` (a privacy check of a protected folder), so `FSEventsFileWatcher` only calls `start` on its own queue.
///
/// `kFSEventStreamCreateFlagNoDefer` (ADR 2026-12-26): the first event after a quiet time comes at once. Without it
/// macOS holds that event back, usually for the latency but up to 1.6 s after many files were written.
struct FSEventStreamFactory: EventStreamStarting {
    private static let contextVersion: CFIndex = 0
    static let createFlags = FSEventStreamCreateFlags(
        kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagWatchRoot | kFSEventStreamCreateFlagUseCFTypes
            | kFSEventStreamCreateFlagNoDefer
    )

    /// Creates the stream on `path`, schedules it on `queue` and starts it.
    /// Returns `nil` if creating or starting fails; nothing is leaked in that case.
    /// The stream retains `sink` (context retain/release callbacks) until it is released.
    func start(path: String, sink: RawEventSink, queue: DispatchQueue) -> FSEventStreamRef? {
        var context = FSEventStreamContext(
            version: Self.contextVersion,
            info: Unmanaged.passUnretained(sink).toOpaque(),
            retain: { info in
                guard let info else { return nil }
                _ = Unmanaged<RawEventSink>.fromOpaque(info).retain()
                return info
            },
            release: { info in
                guard let info else { return }
                Unmanaged<RawEventSink>.fromOpaque(info).release()
            },
            copyDescription: nil
        )
        guard let stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            { _, info, count, paths, flags, _ in
                guard let info else { return }
                let sink = Unmanaged<RawEventSink>.fromOpaque(info).takeUnretainedValue()
                sink.continuation.yield(FSEventStreamFactory.decode(count: count, paths: paths, flags: flags))
            },
            &context,
            [path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            FileSystemTiming.streamLatency.timeInterval,
            Self.createFlags
        ) else { return nil }
        FSEventStreamSetDispatchQueue(stream, queue)
        guard FSEventStreamStart(stream) else {
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            return nil
        }
        return stream
    }

    /// Decodes one callback's arrays (`kFSEventStreamCreateFlagUseCFTypes`: paths is a CFArray of CFString).
    static func decode(
        count: Int,
        paths: UnsafeMutableRawPointer,
        flags: UnsafePointer<FSEventStreamEventFlags>
    ) -> [RawFileEvent] {
        let array = Unmanaged<NSArray>.fromOpaque(paths).takeUnretainedValue()
        var events: [RawFileEvent] = []
        events.reserveCapacity(count)
        for index in 0 ..< min(count, array.count) {
            guard let path = array[index] as? String else { continue }
            events.append(RawFileEvent(path: path, flags: RawFileEventFlags(fsEventFlags: flags[index])))
        }
        return events
    }
}
