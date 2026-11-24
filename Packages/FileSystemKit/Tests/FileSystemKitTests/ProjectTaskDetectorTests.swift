import CoreKit
import FileSystemKit
import Foundation
import Testing

/// Runs against a real temporary directory, removed after each test.
struct ProjectTaskDetectorTests {
    private let detector = ProjectTaskDetector(loggerFactory: LoggerFactory(subsystem: "test.kite.tasks"))

    @Test func groupsComeInOrderMakeScriptsSwift() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try directory.makeFile("Makefile", contents: "build: ## Build\n\tswift build\n")
        try directory.makeFile("package.json", contents: #"{"scripts": {"lint": "eslint ."}}"#)
        try directory.makeFile("Package.swift", contents: "// swift-tools-version: 6.0\n")
        let detection = await detector.detectTasks(in: directory.url)
        #expect(detection.tasks.map(\.commandLine) == ["make build", "npm run lint", "swift build", "swift test"])
        #expect(detection.failures.isEmpty)
    }

    @Test func invalidPackageJSONFailsAloneWhileMakefileTasksStillCome() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try directory.makeFile("Makefile", contents: "test:\n")
        try directory.makeFile("package.json", contents: "{ broken")
        let detection = await detector.detectTasks(in: directory.url)
        #expect(detection.tasks.map(\.name) == ["test"])
        #expect(detection.failures == [
            ProjectTaskSourceFailure(sourcePath: "package.json", error: .invalidPackageJSON(path: "package.json")),
        ])
    }

    @Test func oversizeManifestIsTooLargeAndTheOthersStillCome() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let small = ProjectTaskDetector(
            loggerFactory: LoggerFactory(subsystem: "test.kite.tasks"),
            maxManifestBytes: 32
        )
        try directory.makeFile("Makefile", contents: "a:\n" + String(repeating: "# padding\n", count: 4))
        try directory.makeFile("package.json", contents: #"{"scripts": {"b": "x"}}"#)
        let detection = await small.detectTasks(in: directory.url)
        #expect(detection.tasks.map(\.name) == ["b"])
        #expect(detection.failures == [ProjectTaskSourceFailure(
            sourcePath: "Makefile",
            error: .tooLarge(path: "Makefile")
        )])
    }

    @Test func manifestAtExactlyTheCapIsRead() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let text = "a:\n"
        let exact = ProjectTaskDetector(
            loggerFactory: LoggerFactory(subsystem: "test.kite.tasks"), maxManifestBytes: text.utf8.count
        )
        try directory.makeFile("Makefile", contents: text)
        #expect(await exact.detectTasks(in: directory.url).tasks.map(\.name) == ["a"])
    }

    @Test func unreadableMakefileIsReported() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let file = try directory.makeFile("Makefile", contents: "a:\n")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: file.path(percentEncoded: false))
        defer {
            // Restores access so the temp dir can be removed; a failure only leaves a file in the temp dir.
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o644], ofItemAtPath: file.path(percentEncoded: false)
            )
        }
        let detection = await detector.detectTasks(in: directory.url)
        #expect(detection.failures == [
            ProjectTaskSourceFailure(sourcePath: "Makefile", error: .unreadable(path: "Makefile")),
        ])
    }

    @Test func gnuMakefileWinsOverMakefile() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try directory.makeFile("GNUmakefile", contents: "from_gnu:\n")
        try directory.makeFile("Makefile", contents: "from_plain:\n")
        #expect(await detector.detectTasks(in: directory.url).tasks.map(\.name) == ["from_gnu"])
    }

    @Test(arguments: [
        ("pnpm-lock.yaml", "pnpm run dev"), ("yarn.lock", "yarn run dev"), ("bun.lock", "bun run dev"),
        ("bun.lockb", "bun run dev"), ("package-lock.json", "npm run dev"),
    ])
    func lockfileNextToPackageJSONPicksTheManager(lockfile: String, line: String) async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try directory.makeFile("package.json", contents: #"{"scripts": {"dev": "x"}}"#)
        try directory.makeFile(lockfile)
        #expect(await detector.detectTasks(in: directory.url).tasks.map(\.commandLine) == [line])
    }

    @Test func detectionNeverRunsTheProject() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try directory.makeFile("Makefile", contents: "build:\n\ttouch ran-by-make\n")
        try directory.makeFile("package.json", contents: #"{"scripts": {"postinstall": "touch ran-by-npm"}}"#)
        _ = await detector.detectTasks(in: directory.url)
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.url.path(percentEncoded: false))
        #expect(Set(names) == ["Makefile", "package.json"])
    }

    @Test func emptyFolderHasNoTasksAndNoFailures() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let detection = await detector.detectTasks(in: directory.url)
        #expect(detection.tasks.isEmpty)
        #expect(detection.failures.isEmpty)
    }

    @Test func missingRootIsOneFailure() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let missing = directory.url.appending(path: "gone", directoryHint: .isDirectory)
        let detection = await detector.detectTasks(in: missing)
        #expect(detection.tasks.isEmpty)
        #expect(detection.failures == [ProjectTaskSourceFailure(sourcePath: "", error: .unreadable(path: "gone"))])
    }
}
