import CoreKit
import Foundation
@testable import Kite
import Testing

/// `ProblemLocationResolver` (step 47, FR-RUN-08) against a temporary project: an absolute path inside, a path relative
/// to the run folder, then to the project root; a path outside the project, a missing one and a folder do not open.
final class ProblemLocationResolverTests {
    private let base: URL
    private let project: URL
    private let package: URL
    private let outside: URL
    private let resolver = ProblemLocationResolver()

    init() throws {
        base = FileManager.default.temporaryDirectory
            .appending(path: "kite-run-resolver-" + UUID().uuidString, directoryHint: .isDirectory)
        project = base.appending(path: "maple", directoryHint: .isDirectory)
        package = project.appending(path: "Packages/Core", directoryHint: .isDirectory)
        outside = base.appending(path: "elsewhere", directoryHint: .isDirectory)
        for folder in [package.appending(path: "Sources", directoryHint: .isDirectory), outside] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        for file in ["Packages/Core/Sources/Model.swift", "README.md", "src/app.ts"] {
            let url = project.appending(path: file, directoryHint: .notDirectory)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try Data("x".utf8).write(to: url)
        }
        try Data("x".utf8).write(to: outside.appending(path: "Other.swift", directoryHint: .notDirectory))
    }

    deinit {
        // Best-effort cleanup of the test's own temporary folder; a leftover there harms nothing.
        try? FileManager.default.removeItem(at: base)
    }

    private func location(_ path: String, runFolder: URL? = nil) -> ProblemLocation {
        resolver.location(of: path, runFolder: runFolder ?? project, projectRoot: project)
    }

    @Test func anAbsolutePathInsideTheProjectOpens() {
        let file = project.appending(path: "README.md").path(percentEncoded: false)
        #expect(location(file).url?.lastPathComponent == "README.md")
        guard case let .file(url, relative) = location(file) else {
            Issue.record("unresolved")
            return
        }
        #expect(relative == "README.md")
        #expect(url == project.appending(path: "README.md", directoryHint: .notDirectory))
    }

    @Test func aRelativePathIsTriedAgainstTheRunFolderFirst() {
        guard case let .file(url, relative) = location("Sources/Model.swift", runFolder: package) else {
            Issue.record("unresolved")
            return
        }
        #expect(relative == "Packages/Core/Sources/Model.swift")
        #expect(url.lastPathComponent == "Model.swift")
    }

    @Test func aRelativePathFallsBackToTheProjectRoot() {
        guard case let .file(_, relative) = location("src/app.ts", runFolder: package) else {
            Issue.record("unresolved")
            return
        }
        #expect(relative == "src/app.ts")
    }

    @Test func aPathOutsideTheProjectDoesNotOpen() {
        let file = outside.appending(path: "Other.swift").path(percentEncoded: false)
        #expect(location(file) == .unresolved(.outsideProject))
        #expect(location("../elsewhere/Other.swift") == .unresolved(.outsideProject))
    }

    @Test func aMissingFileDoesNotOpen() {
        #expect(location("Sources/Gone.swift", runFolder: package) == .unresolved(.missing))
        #expect(location(project.appending(path: "gone.c").path(percentEncoded: false)) == .unresolved(.missing))
    }

    @Test func aFolderDoesNotOpen() {
        #expect(location("Packages/Core") == .unresolved(.notARegularFile))
    }

    @Test func aLinkLeadingOutOfTheProjectDoesNotOpen() throws {
        let link = project.appending(path: "linked.swift", directoryHint: .notDirectory)
        try FileManager.default.createSymbolicLink(
            at: link, withDestinationURL: outside.appending(path: "Other.swift")
        )
        #expect(location("linked.swift") == .unresolved(.outsideProject))
    }

    @Test func everyProblemGetsItsLocationInOrder() async {
        let problems = [
            BuildProblem(path: "src/app.ts", line: 3, column: 7, severity: .error, message: "a"),
            BuildProblem(path: "missing.c", line: 1, column: nil, severity: .warning, message: "b"),
            BuildProblem(path: "src/app.ts", line: 9, column: 1, severity: .note, message: "c"),
        ]
        let locations = await resolver.locations(for: problems, runFolder: project, projectRoot: project)
        #expect(locations.map { $0.url != nil } == [true, false, true])
        #expect(locations[1] == .unresolved(.missing))
    }
}
