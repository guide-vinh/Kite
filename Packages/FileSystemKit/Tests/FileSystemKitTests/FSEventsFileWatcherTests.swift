import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

/// Integration tests against real FSEvents in a temp dir. Every wait is bounded by `TestTiming`.
extension FileSystemIntegrationTests {
    struct FSEventsFileWatcherTests {
        static let fullLifecycle: [WatcherLifecycleEvent] = [.started, .stopped, .deallocated]

        let recorder = LifecycleRecorder()
        var watcher: FSEventsFileWatcher {
            FSEventsFileWatcher(loggerFactory: LoggerFactory(subsystem: "FileSystemKitTests")) { [recorder] in
                recorder.record($0)
            }
        }

        static func directory(_ temp: TemporaryDirectory, _ relative: String) -> URL {
            temp.url.appending(path: relative, directoryHint: .isDirectory).standardized
        }

        /// Waits (bounded) until the session was started, stopped (stream invalidated and released) and deallocated.
        func lifecycleCompletes() async -> Bool {
            let recorder = recorder
            let expected = Self.fullLifecycle
            return await Polling.waitUntil { recorder.recorded == expected }
        }

        func startCollecting(_ temp: TemporaryDirectory) async throws -> EventCollector {
            let collector = EventCollector()
            try await collector.start(watcher.events(for: temp.url, debounce: TestTiming.watcherDebounce))
            return collector
        }

        /// Waits (bounded) until some event reports `directory`; on timeout records what did arrive.
        func expectEvent(for directory: URL, from collector: EventCollector) async {
            let arrived = await Polling.waitUntil { await collector.allDirectories.contains(directory) }
            let events = await collector.events
            #expect(arrived, "no event for \(directory.path(percentEncoded: false)); got \(events)")
        }

        @Test func createInSubdirectoryReportsSubdirectory() async throws {
            let temp = try TemporaryDirectory()
            defer { temp.remove() }
            try temp.makeDirectory("sub")
            let collector = try await startCollecting(temp)
            defer { Task { await collector.cancel() } }

            try temp.makeFile("sub/new.txt")

            let subdirectory = Self.directory(temp, "sub")
            await expectEvent(for: subdirectory, from: collector)
        }

        @Test func deleteReportsParentDirectory() async throws {
            let temp = try TemporaryDirectory()
            defer { temp.remove() }
            let file = try temp.makeFile("root-file.txt")
            try temp.makeDirectory("sub")
            let nested = try temp.makeFile("sub/old.txt")
            let collector = try await startCollecting(temp)
            defer { Task { await collector.cancel() } }

            try FileManager.default.removeItem(at: nested)
            try FileManager.default.removeItem(at: file)

            let subdirectory = Self.directory(temp, "sub")
            await expectEvent(for: subdirectory, from: collector)
            await expectEvent(for: temp.url.standardized, from: collector)
        }

        @Test func renameReportsParentDirectory() async throws {
            let temp = try TemporaryDirectory()
            defer { temp.remove() }
            try temp.makeDirectory("sub")
            let source = try temp.makeFile("sub/before.txt")
            let collector = try await startCollecting(temp)
            defer { Task { await collector.cancel() } }

            try FileManager.default.moveItem(at: source, to: Self.directory(temp, "sub").appending(path: "after.txt"))

            let subdirectory = Self.directory(temp, "sub")
            await expectEvent(for: subdirectory, from: collector)
        }

        @Test func cancellingConsumerStopsAndReleasesStream() async throws {
            let temp = try TemporaryDirectory()
            defer { temp.remove() }
            let collector = try await startCollecting(temp)
            #expect(recorder.recorded == [.started])

            await collector.cancel()

            #expect(await Polling.waitUntil { await collector.finished })
            #expect(await lifecycleCompletes())
        }

        @Test func droppingStreamStopsAndReleasesStream() async throws {
            let temp = try TemporaryDirectory()
            defer { temp.remove() }
            do {
                let stream = try await watcher.events(for: temp.url, debounce: TestTiming.watcherDebounce)
                _ = stream
            }

            #expect(await lifecycleCompletes())
        }

        @Test func missingRootThrowsNotFound() async throws {
            let temp = try TemporaryDirectory()
            defer { temp.remove() }
            let missing = temp.url.appending(path: "missing", directoryHint: .isDirectory)

            await #expect(throws: FileSystemError.notFound(missing)) {
                try await watcher.events(for: missing, debounce: TestTiming.watcherDebounce)
            }
            #expect(recorder.recorded.isEmpty)
        }

        @Test func fileRootThrowsNotADirectory() async throws {
            let temp = try TemporaryDirectory()
            defer { temp.remove() }
            let file = try temp.makeFile("file.txt")

            await #expect(throws: FileSystemError.notADirectory(file)) {
                try await watcher.events(for: file, debounce: TestTiming.watcherDebounce)
            }
        }
    }
}
