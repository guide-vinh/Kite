import CoreKit
import FileSystemKit
import Foundation
import Testing

/// Quick Open performance on a generated, nested 50,000-file project (CLAUDE.md §7; brief 19).
///
/// Opt-in like `DirectoryListerPerformanceTests` (creating 50k files floods `fseventsd`):
/// `make perf-search` runs it optimized (`swift test -c release -Xswiftc -enable-testing`), `make perf-search-debug`
/// in the Debug build the app is run with.
///
/// Per query two measurements, 3 runs each:
/// - **typed**: the query typed one character at a time, each keystroke's latency recorded; asserted in both builds:
///   median keystroke < 50 ms. The worst keystroke is reported.
/// - **cold**: the whole query at once (pasted); asserted only in the optimized build.
extension FileSystemIntegrationTests {
    struct SearchPerformanceTests {
        static let topFolders = 50
        static let subfolders = 20
        static let filesPerFolder = 50
        static let fileCount = topFolders * subfolders * filesPerFolder
        static let runs = 3
        static let keystrokeBudget: Duration = .milliseconds(50)
        static let resultLimit = 50
        static let queries = ["view", "mod7feat3", "FCV", "controller.swift", "a", "readme", "zzzq"]
        static let words = ["View", "Controller", "Model", "Service", "Helper", "Store", "Router", "Cell", "Test"]
        static let isEnabled = ProcessInfo.processInfo.environment["KITE_PERF_TESTS"] != nil
        #if DEBUG
            static let assertsCold = false
            static let buildName = "Debug"
        #else
            static let assertsCold = true
            static let buildName = "optimized"
        #endif

        /// One keystroke: the query text after it and its latency.
        struct Keystroke {
            let text: String
            let duration: Duration
        }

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
            print("PERF search [\(Self.buildName)] index build + first results (\(Self.fileCount) files): "
                + Self.summary(builds))
            let built = try #require(index)
            #expect(await built.count == Self.fileCount + Self.topFolders + Self.topFolders * Self.subfolders)

            for query in Self.queries {
                await Self.measureTyped(query, index: built)
                await Self.measureCold(query, index: built)
            }
        }

        static func measureTyped(_ query: String, index: ProjectFileIndex) async {
            var keystrokes: [Keystroke] = []
            for _ in 0 ..< runs {
                await keystrokes.append(contentsOf: typed(query, index: index))
            }
            let durations = keystrokes.map(\.duration)
            let worst = keystrokes.max { $0.duration < $1.duration }
            print("PERF search [\(buildName)] typed \"\(query)\" (\(query.count) keystrokes x \(runs) runs): "
                + "\(summary(durations)); worst keystroke \"\(worst?.text ?? "")\" "
                + milliseconds(worst?.duration ?? .zero))
            #expect(median(durations) < keystrokeBudget, "typed median for \(query)")
        }

        /// The whole query at once. A different query is searched first (unmeasured), so the measured search never
        /// continues from the same query.
        static func measureCold(_ query: String, index: ProjectFileIndex) async {
            var durations: [Duration] = []
            for _ in 0 ..< runs {
                _ = await index.search(coldReset, limit: resultLimit)
                await durations.append(ContinuousClock().measure {
                    _ = await index.search(query, limit: resultLimit)
                })
            }
            print("PERF search [\(buildName)] cold \"\(query)\": \(summary(durations))")
            if assertsCold {
                #expect(median(durations) < keystrokeBudget, "cold median for \(query)")
            }
        }

        /// Not a prefix of any of `queries`.
        static let coldReset = "#"

        /// Types `query` one character at a time and measures each keystroke's search.
        static func typed(_ query: String, index: ProjectFileIndex) async -> [Keystroke] {
            var text = ""
            var keystrokes: [Keystroke] = []
            for character in query {
                text.append(character)
                let current = text
                let duration = await ContinuousClock().measure {
                    _ = await index.search(current, limit: resultLimit)
                }
                keystrokes.append(Keystroke(text: current, duration: duration))
            }
            return keystrokes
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

        static func median(_ durations: [Duration]) -> Duration {
            durations.sorted()[durations.count / 2]
        }

        static func summary(_ durations: [Duration]) -> String {
            let sorted = durations.sorted()
            return "min \(milliseconds(sorted[0])) median \(milliseconds(median(durations))) "
                + "max \(milliseconds(sorted[sorted.count - 1]))"
        }

        static func milliseconds(_ duration: Duration) -> String {
            let value = Double(duration.components.seconds) * 1000 + Double(duration.components.attoseconds) / 1e15
            return String(format: "%.1f ms", value)
        }
    }
}
