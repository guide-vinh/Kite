import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

/// The watch session's debounce on a `ManualDebounceClock`: the tests decide when time passes, nothing sleeps and
/// nothing measures elapsed time. Raw events are fed straight into the session (its FSEventStream watches an untouched
/// temp folder and is not pumped), with the production debounce constants.
@Suite(.timeLimit(.minutes(1)))
struct WatchSessionDebounceTests {
    private static let debounce = FileSystemTiming.defaultDebounce
    private static let justBefore: Duration = .milliseconds(1)

    private struct Harness {
        let session: WatchSession
        let events: AsyncStream<FileChangeEvent>
        let rootPath: String

        func receive(_ folders: String...) async {
            await session.receive(folders.map { RawFileEvent(path: rootPath + "/" + $0 + "/file.txt") })
        }
    }

    private func makeHarness(_ temp: TemporaryDirectory, clock: ManualDebounceClock) throws -> Harness {
        let coalescer = PathCoalescer(root: temp.url)
        let (_, rawContinuation) = AsyncStream.makeStream(of: [RawFileEvent].self)
        let queue = DispatchSerialQueue(label: "FileSystemKitTests.debounce")
        let stream = try #require(FSEventStreamFactory().start(
            path: coalescer.resolvedRootPath, sink: RawEventSink(continuation: rawContinuation), queue: queue
        ))
        let (events, output) = AsyncStream.makeStream(of: FileChangeEvent.self)
        let configuration = WatchSessionConfiguration(
            coalescer: coalescer, debounce: Self.debounce, clock: clock, rawContinuation: rawContinuation,
            output: output, logger: LoggerFactory(subsystem: "FileSystemKitTests").logger(for: .fileSystemKit),
            lifecycle: { _ in }
        )
        let session = WatchSession(stream: stream, queue: queue, configuration: configuration)
        return Harness(session: session, events: events, rootPath: coalescer.resolvedRootPath)
    }

    private func folderNames(_ event: FileChangeEvent?) -> Set<String> {
        Set(event?.directories.map(\.lastPathComponent) ?? [])
    }

    /// A burst inside one interval is one batch (a batch just before the deadline postpones it); a batch after the
    /// interval is a second one.
    @Test func burstWithinTheIntervalIsOneBatchAndALaterBatchIsAnother() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let clock = ManualDebounceClock()
        let harness = try makeHarness(temp, clock: clock)
        var events = harness.events.makeAsyncIterator()

        await harness.receive("a", "b")
        await harness.receive("c")
        clock.advance(by: Self.debounce - Self.justBefore)
        await harness.receive("d")
        clock.advance(by: Self.debounce - Self.justBefore)
        await harness.receive("e")
        clock.advance(by: Self.debounce)
        let first = await events.next()
        await harness.receive("f")
        clock.advance(by: Self.debounce)
        let second = await events.next()
        await harness.session.stop()

        #expect(folderNames(first) == ["a", "b", "c", "d", "e"])
        #expect(folderNames(second) == ["f"])
        #expect(await events.next() == nil)
    }

    /// Batches that keep arriving inside the interval are flushed no later than `maxCoalescingDelay` after the first.
    @Test func continuousBatchesFlushAtTheMaximumCoalescingDelay() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let clock = ManualDebounceClock()
        let harness = try makeHarness(temp, clock: clock)
        var events = harness.events.makeAsyncIterator()
        let step = Self.debounce - Self.justBefore
        var elapsed: Duration = .zero
        var folders: Set<String> = []

        while elapsed + step < FileSystemTiming.maxCoalescingDelay {
            let folder = "f\(folders.count)"
            folders.insert(folder)
            await harness.receive(folder)
            clock.advance(by: step)
            elapsed += step
        }
        await harness.receive("last")
        clock.advance(by: FileSystemTiming.maxCoalescingDelay - elapsed)
        let flushed = await events.next()
        await harness.session.stop()

        #expect(folders.count >= 2)
        #expect(folderNames(flushed) == folders.union(["last"]))
    }
}
