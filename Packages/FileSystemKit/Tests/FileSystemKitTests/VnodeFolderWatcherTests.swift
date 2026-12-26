import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

/// The direct folder watch against real folders. "Watched" is read from the descriptors this process holds on them.
@Suite(.timeLimit(.minutes(1)))
struct VnodeFolderWatcherTests {
    private static let loggerFactory = LoggerFactory(subsystem: "FileSystemKitTests")

    /// One running watch on a temp folder.
    private struct Harness {
        let temp: TemporaryDirectory
        let feed: AsyncStream<[URL]>.Continuation
        let collector = FolderChangeCollector()

        init(limit: Int = FileSystemLimits.maxWatchedFolders) async throws {
            try await self.init(watcher: VnodeFolderWatcher(loggerFactory: loggerFactory, limit: limit))
        }

        init(watcher: VnodeFolderWatcher) async throws {
            temp = try TemporaryDirectory()
            let (folders, feed) = AsyncStream.makeStream(of: [URL].self)
            self.feed = feed
            await collector.start(watcher.changes(in: folders))
        }

        func folder(_ name: String) -> URL {
            temp.url.appending(path: name, directoryHint: .isDirectory)
        }

        /// Gives the set and waits until exactly `watched` (relative paths, "" is the root) is open.
        func watch(_ folders: [URL], watched: Set<String>) async {
            feed.yield(folders)
            await expectWatched(watched)
        }

        func expectWatched(_ expected: Set<String>) async {
            let url = temp.url
            let isReached = await Polling.waitUntil { OpenDescriptors.paths(under: url) == expected }
            #expect(isReached, "watched: \(OpenDescriptors.paths(under: url)), expected \(expected)")
        }

        func expectReported(_ name: String) async {
            let collector = collector
            #expect(await Polling.waitUntil { await collector.names.contains(name) }, "\(name) is reported")
        }

        func end() async {
            feed.finish()
            await expectWatched([])
            temp.remove()
        }
    }

    @Test func creatingRenamingAndDeletingAnEntryAreReported() async throws {
        let harness = try await Harness()
        let sub = try harness.temp.makeDirectory("sub")
        await harness.watch([harness.temp.url, sub], watched: ["", "/sub"])

        let file = try harness.temp.makeFile("sub/a.txt")
        await harness.expectReported("sub")
        #expect(await !harness.collector.names.contains(harness.temp.url.lastPathComponent), "only the folder itself")
        await harness.collector.clear()

        let renamed = sub.appending(path: "b.txt")
        try FileManager.default.moveItem(at: file, to: renamed)
        await harness.expectReported("sub")
        await harness.collector.clear()

        try FileManager.default.removeItem(at: renamed)
        await harness.expectReported("sub")
        await harness.collector.clear()

        try harness.temp.makeDirectory("sub/inner")
        await harness.expectReported("sub")
        await harness.end()
    }

    @Test func aFolderTakenOutOfTheSetIsNotReported() async throws {
        let harness = try await Harness()
        let sub = try harness.temp.makeDirectory("sub")
        await harness.watch([harness.temp.url, sub], watched: ["", "/sub"])
        await harness.watch([harness.temp.url], watched: [""])

        try harness.temp.makeFile("sub/a.txt")
        try harness.temp.makeFile("later.txt")
        await harness.expectReported(harness.temp.url.lastPathComponent) // Changed after `sub`: `sub` had its turn.
        #expect(await !harness.collector.names.contains("sub"))
        await harness.end()
    }

    /// Its watched subfolders go with it: their sources would follow the folder that was moved away.
    @Test func aFolderReplacedAtTheSamePathIsWatchedAgainAfterTheNextUpdate() async throws {
        let harness = try await Harness()
        let sub = try harness.temp.makeDirectory("sub")
        let inner = try harness.temp.makeDirectory("sub/inner")
        let set = [harness.temp.url, sub, inner]
        await harness.watch(set, watched: ["", "/sub", "/sub/inner"])

        try FileManager.default.moveItem(at: sub, to: harness.folder("moved"))
        await harness.expectReported("sub")
        await harness.expectWatched([""])
        try harness.temp.makeDirectory("sub/inner")
        await harness.watch(set, watched: ["", "/sub", "/sub/inner"])
        await harness.collector.clear()
        try harness.temp.makeFile("sub/inner/a.txt")
        await harness.expectReported("inner")

        try FileManager.default.removeItem(at: sub)
        await harness.expectReported("sub")
        await harness.expectWatched([""])
        try harness.temp.makeDirectory("sub")
        await harness.watch(set, watched: ["", "/sub"])
        await harness.end()
    }

    /// The first folders are watched up to the limit; one that cannot be opened takes no place.
    @Test func theLimitKeepsTheFirstFolders() async throws {
        let harness = try await Harness(limit: 3)
        let folders = try ["a", "b", "c"].map { try harness.temp.makeDirectory($0) }
        await harness.watch([harness.temp.url] + folders, watched: ["", "/a", "/b"])
        await harness.watch([harness.temp.url, folders[2], folders[0]], watched: ["", "/c", "/a"])
        await harness.watch([harness.temp.url, harness.folder("missing"), folders[1]], watched: ["", "/b"])
        await harness.end()
    }

    /// Two projects share one limit; the second one's root is watched all the same, and gets places as they come free.
    @Test func watchesOfOneWatcherShareTheLimitAndEveryRootIsWatched() async throws {
        let watcher = VnodeFolderWatcher(loggerFactory: Self.loggerFactory, limit: 2)
        let first = try await Harness(watcher: watcher)
        let second = try await Harness(watcher: watcher)
        try await first.watch([first.temp.url, first.temp.makeDirectory("a")], watched: ["", "/a"])
        let set = try [second.temp.url, second.temp.makeDirectory("b")]
        await second.watch(set, watched: [""])
        await first.end()
        await second.watch(set, watched: ["", "/b"])
        await second.end()
    }

    @Test func cancellingTheConsumerClosesEveryDescriptor() async throws {
        let harness = try await Harness()
        defer { harness.temp.remove() }
        try await harness.watch([harness.temp.url, harness.temp.makeDirectory("sub")], watched: ["", "/sub"])
        await harness.collector.cancel()
        await harness.expectWatched([])
        let collector = harness.collector
        #expect(await Polling.waitUntil { await collector.isFinished })
    }

    /// On a clock the test moves: nothing before the debounce has passed, then one report for the whole burst.
    @Test func aBurstIsOneReportAfterTheDebounce() async throws {
        let clock = ManualDebounceClock()
        let harness = try await Harness(
            watcher: VnodeFolderWatcher(loggerFactory: Self.loggerFactory, limit: 4, clock: clock)
        )
        let folders = try ["a", "b"].map { try harness.temp.makeDirectory($0) }
        await harness.watch([harness.temp.url] + folders, watched: ["", "/a", "/b"])
        try harness.temp.makeFile("a/1.txt")
        #expect(await Polling.waitUntil { clock.sleeperCount == 1 })
        #expect(await harness.collector.batches.isEmpty)
        clock.advance(by: FileSystemTiming.folderWatchDebounce)
        await harness.expectReported("a")
        #expect(await harness.collector.batches == [["a"]])
        await harness.end()
    }
}
