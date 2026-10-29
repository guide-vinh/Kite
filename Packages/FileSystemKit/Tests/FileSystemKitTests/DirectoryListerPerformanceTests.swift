import CoreKit
import FileSystemKit
import Foundation
import Testing

/// Performance evidence for CLAUDE.md §7 (handles 50k files): one directory with 50,000 entries.
///
/// Opt-in: creating and deleting 50k files backlogs `fseventsd` for several seconds, which delays the
/// FSEvents watcher tests past their bounds. Run it on its own:
/// `KITE_PERF_TESTS=1 swift test --package-path Packages/FileSystemKit --filter DirectoryListerPerformanceTests`
extension FileSystemIntegrationTests {
    struct DirectoryListerPerformanceTests {
        static let entryCount = 50000
        static let runs = 3
        static let enableVariable = "KITE_PERF_TESTS"
        static let isEnabled = ProcessInfo.processInfo.environment[enableVariable] != nil

        @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"))
        func listsFiftyThousandEntries() async throws {
            let temp = try TemporaryDirectory()
            defer { temp.remove() }
            for index in 0 ..< Self.entryCount {
                let path = temp.url.appending(path: "file\(index).txt").path(percentEncoded: false)
                #expect(FileManager.default.createFile(atPath: path, contents: nil))
            }
            let lister = FileManagerDirectoryLister(
                loggerFactory: LoggerFactory(subsystem: "FileSystemKitTests"),
                locale: Locale(identifier: "en_US")
            )
            let clock = ContinuousClock()
            var durations: [Duration] = []

            for _ in 0 ..< Self.runs {
                var result: [FileNode] = []
                let duration = try await clock.measure {
                    result = try await lister.children(of: temp.url, options: ListingOptions())
                }
                #expect(result.count == Self.entryCount)
                #expect(duration < TestTiming.fiftyThousandListingBound)
                durations.append(duration)
            }

            let sorted = durations.sorted()
            let summary = "min \(sorted[0]) median \(sorted[sorted.count / 2]) max \(sorted[sorted.count - 1])"
            print("PERF 50k: \(summary)")
        }
    }
}
