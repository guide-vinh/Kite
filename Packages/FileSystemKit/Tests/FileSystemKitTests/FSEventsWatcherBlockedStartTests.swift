import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

/// LC6: `FSEventStreamCreate` blocked the main thread in a kernel `open()` (a privacy check of the project folder).
/// The watcher now creates the stream on its own queue: a caller on the main actor keeps running while the creation is
/// held back, and the stream still delivers events once it is created. No wall-clock budget here (that is
/// `AppTests/WorkspaceBlockedWatchTests`); the proof is that main-actor code runs while the starter is still blocked.
extension FileSystemIntegrationTests {
    @MainActor
    struct FSEventsWatcherBlockedStartTests {
        private static func watcher(_ starter: BlockingStreamStarter) -> FSEventsFileWatcher {
            FSEventsFileWatcher(loggerFactory: LoggerFactory(subsystem: "FileSystemKitTests"), starter: starter) { _ in
            }
        }

        @Test func aBlockedStreamCreationLeavesTheMainActorFreeAndEventsArriveAfterIt() async throws {
            let temp = try TemporaryDirectory()
            defer { temp.remove() }
            try temp.makeDirectory("sub")
            let starter = BlockingStreamStarter()
            let watcher = Self.watcher(starter)
            let pending = Task { @MainActor in
                try await watcher.events(for: temp.url, debounce: TestTiming.watcherDebounce)
            }

            // This main-actor test body runs (polls, then reads) while the creation is held back on the watch's queue.
            #expect(await Polling.waitUntil { starter.isBlocked }, "the starter was entered off the main actor")
            #expect(starter.isBlocked, "the main actor ran while FSEventStreamCreate was still blocked")

            starter.unblock()
            let collector = EventCollector()
            try await collector.start(pending.value)
            defer { Task { await collector.cancel() } }
            #expect(starter.hasReturned)

            try temp.makeFile("sub/new.txt")
            let subdirectory = temp.url.appending(path: "sub", directoryHint: .isDirectory).standardized
            let arrived = await Polling.waitUntil { await collector.allDirectories.contains(subdirectory) }
            #expect(arrived, "events arrive once the blocked creation returns")
        }

        @Test func aMissingRootStillThrowsFromTheWatchQueue() async throws {
            let temp = try TemporaryDirectory()
            defer { temp.remove() }
            let missing = temp.url.appending(path: "missing", directoryHint: .isDirectory)
            let watcher = Self.watcher(BlockingStreamStarter())

            await #expect(throws: FileSystemError.notFound(missing)) {
                try await watcher.events(for: missing, debounce: TestTiming.watcherDebounce)
            }
        }
    }
}
