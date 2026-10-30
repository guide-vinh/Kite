import CoreKit
import FileSystemKit
import Foundation
import Testing

/// Quick Open performance on a generated, nested 50,000-file project (CLAUDE.md §7; brief 19).
///
/// Opt-in like `DirectoryListerPerformanceTests` (creating 50k files floods `fseventsd`):
/// `make perf-search` runs it optimized (`swift test -c release -Xswiftc -enable-testing`); without `-c release` it
/// measures the Debug build, which is much slower for the matcher's tight loops.
extension FileSystemIntegrationTests {
    struct SearchPerformanceTests {
        static let topFolders = 50
        static let subfolders = 20
        static let filesPerFolder = 50
        static let fileCount = topFolders * subfolders * filesPerFolder
        static let runs = 3
        static let keystrokeRuns = 7
        static let keystrokeBudget: Duration = .milliseconds(50)
        static let resultLimit = 50
        static let queries = ["view", "mod7feat3", "FCV", "controller.swift", "a", "readme", "zzzq"]
        static let words = ["View", "Controller", "Model", "Service", "Helper", "Store", "Router", "Cell", "Test"]
        static let isEnabled = ProcessInfo.processInfo.environment["KITE_PERF_TESTS"] != nil

        @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"))
        func indexBuildAndKeystrokeLatencyOnFiftyThousandFiles() async throws {
            let temp = try TemporaryDirectory()
            defer { temp.remove() }
            try Self.makeFixture(temp)

            var builds: [Duration] = []
            var index: ProjectFileIndex?
            for _ in 0 ..< Self.runs {
                let (duration, built) = try await Self.buildAndFirstResults(root: temp.url)
                builds.append(duration)
                index = built
            }
            print("PERF search index build + first results (\(Self.fileCount) files): \(Self.summary(builds))")
            let built = try #require(index)
            #expect(await built.count == Self.fileCount + Self.topFolders + Self.topFolders * Self.subfolders)

            for query in Self.queries {
                let durations = await Self.keystrokes(query, index: built)
                print("PERF search keystroke \"\(query)\": \(Self.summary(durations))")
                #expect(durations.sorted()[durations.count / 2] < Self.keystrokeBudget, "median for \(query)")
            }
        }

        static func buildAndFirstResults(root: URL) async throws -> (Duration, ProjectFileIndex) {
            let factory = LoggerFactory(subsystem: "FileSystemKitTests")
            let index = ProjectFileIndex(
                gitEnumerator: nil, walkEnumerator: FileManagerProjectEnumerator(loggerFactory: factory),
                loggerFactory: factory
            )
            var first: [FuzzyMatch] = []
            let duration = try await ContinuousClock().measure {
                try await index.rebuild(root: root, options: FileIndexOptions())
                first = await index.search(queries[0], limit: resultLimit)
            }
            #expect(first.count == resultLimit)
            return (duration, index)
        }

        static func keystrokes(_ query: String, index: ProjectFileIndex) async -> [Duration] {
            var durations: [Duration] = []
            for _ in 0 ..< keystrokeRuns {
                await durations.append(ContinuousClock().measure {
                    _ = await index.search(query, limit: resultLimit)
                })
            }
            return durations
        }

        /// `mod<i>/feat<j>/<Word><Word><k>.swift`: 50 × 20 folders of 50 files.
        static func makeFixture(_ temp: TemporaryDirectory) throws {
            for top in 0 ..< topFolders {
                for sub in 0 ..< subfolders {
                    let folder = try temp.makeDirectory("mod\(top)/feat\(sub)")
                    for file in 0 ..< filesPerFolder {
                        let first = words[(top + file) % words.count]
                        let second = words[(sub + file / words.count) % words.count]
                        let path = folder.appending(path: "\(first)\(second)\(file).swift").path(percentEncoded: false)
                        #expect(FileManager.default.createFile(atPath: path, contents: nil))
                    }
                }
            }
        }

        static func summary(_ durations: [Duration]) -> String {
            let sorted = durations.sorted()
            return "min \(milliseconds(sorted[0])) median \(milliseconds(sorted[sorted.count / 2])) "
                + "max \(milliseconds(sorted[sorted.count - 1]))"
        }

        static func milliseconds(_ duration: Duration) -> String {
            let value = Double(duration.components.seconds) * 1000 + Double(duration.components.attoseconds) / 1e15
            return String(format: "%.1f ms", value)
        }
    }
}
