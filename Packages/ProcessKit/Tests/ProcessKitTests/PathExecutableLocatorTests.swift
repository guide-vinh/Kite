import CoreKit
import Foundation
import ProcessKit
import Testing

struct PathExecutableLocatorTests {
    private let locator = PathExecutableLocator()

    private func environment(path: String?) -> ShellEnvironment {
        ShellEnvironment(shell: nil, variables: path.map { ["PATH": $0] } ?? [:], source: .loginShell)
    }

    @Test func findsExecutableOnPath() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let tool = try directory.makeFile("kite-tool", executable: true, in: "bin")
        let searchPath = "\(directory.url.appendingPathComponent("empty").path)::\(tool.deletingLastPathComponent().path)"
        #expect(locator.locate("kite-tool", in: environment(path: searchPath))?.path == tool.path)
    }

    @Test func nilWhenAbsent() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        #expect(locator.locate("kite-tool", in: environment(path: directory.url.path)) == nil)
    }

    @Test func nilForNonExecutableFile() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try directory.makeFile("kite-tool", executable: false)
        #expect(locator.locate("kite-tool", in: environment(path: directory.url.path)) == nil)
    }

    @Test func nilForDirectory() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        _ = try directory.makeDirectory("kite-tool")
        #expect(locator.locate("kite-tool", in: environment(path: directory.url.path)) == nil)
    }

    @Test func firstPathEntryWins() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let first = try directory.makeFile("kite-tool", executable: true, in: "first")
        let second = try directory.makeFile("kite-tool", executable: true, in: "second")
        let searchPath = [first, second].map { $0.deletingLastPathComponent().path }.joined(separator: ":")
        #expect(locator.locate("kite-tool", in: environment(path: searchPath))?.path == first.path)
    }

    @Test func nilForNameWithSlashOrEmptyName() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try directory.makeFile("kite-tool", executable: true, in: "bin")
        let searchPath = directory.url.path
        #expect(locator.locate("bin/kite-tool", in: environment(path: searchPath)) == nil)
        #expect(locator.locate("", in: environment(path: searchPath)) == nil)
    }

    @Test func nilWithoutPath() {
        #expect(locator.locate("sh", in: environment(path: nil)) == nil)
    }
}
