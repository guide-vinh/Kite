import CoreKit
import Darwin
import Foundation
import os
@testable import TerminalKit
import Testing

/// Shared helpers for TerminalKit tests. Nothing here depends on the developer's machine state:
/// the shell is located on the system default PATH (`confstr(_CS_PATH)`) and HOME points to a temp dir.
@MainActor
enum TerminalTestSupport {
    static let processTimeout: Duration = .seconds(10)
    static let pollInterval: Duration = .milliseconds(20)
    /// How long to keep watching for a (wrong) second `onExit` call.
    static let settleInterval: Duration = .milliseconds(500)
    static let fontSize: Double = 13
    static let missingFontName = "Kite-Test-Font-That-Does-Not-Exist"
    static let logger = LoggerFactory(subsystem: "TerminalKitTests").logger(for: .terminalKit)

    static func systemDefaultPath() throws -> String {
        let length = confstr(_CS_PATH, nil, 0)
        try #require(length > 0)
        var buffer = [CChar](repeating: 0, count: length)
        confstr(_CS_PATH, &buffer, length)
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }

    static func systemShell() throws -> URL {
        let candidates = try systemDefaultPath().split(separator: ":").map {
            URL(filePath: String($0), directoryHint: .isDirectory).appending(path: "sh")
        }
        let shell = candidates.first { FileManager.default.isExecutableFile(atPath: $0.path(percentEncoded: false)) }
        return try #require(shell)
    }

    static func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "TerminalKitTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// Physical path (`pwd -P`), e.g. with `/private` in front of `/var`.
    static func physicalPath(of url: URL) throws -> String {
        let pointer = try #require(realpath(url.path(percentEncoded: false), nil))
        defer { free(pointer) }
        return String(cString: pointer)
    }

    /// A configuration whose shell reads no user rc files (HOME, ZDOTDIR, ENV point into `directory`).
    static func isolatedConfiguration(
        directory: URL,
        shell: URL?,
        fontName: String = missingFontName
    ) throws -> TerminalConfiguration {
        let environment = try ShellEnvironment(
            shell: shell,
            variables: ["PATH": systemDefaultPath()],
            source: .loginShell
        )
        let home = directory.path(percentEncoded: false)
        return TerminalConfiguration(
            workingDirectory: directory,
            shellEnvironment: environment,
            fontName: fontName,
            fontSize: fontSize,
            environmentOverrides: [
                "HOME": home,
                "ZDOTDIR": home,
                "ENV": directory.appending(path: "no-env-file").path(percentEncoded: false),
            ]
        )
    }

    static func makeSession(
        _ configuration: TerminalConfiguration,
        policy: ClipboardWritePolicy = .deny,
        writer: SpyClipboardWriter = SpyClipboardWriter()
    ) -> SwiftTermSession {
        SwiftTermSession(
            configuration: configuration,
            logger: logger,
            locale: Locale(identifier: "en_US"),
            clipboardWritePolicy: policy,
            clipboardWriter: writer
        )
    }

    /// Polls on the main actor (which lets the main queue deliver SwiftTerm's callbacks) until `condition`.
    static func waitUntil(timeout: Duration = processTimeout, _ condition: () -> Bool) async throws -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while !condition() {
            if clock.now >= deadline {
                return false
            }
            try await Task.sleep(for: pollInterval)
        }
        return true
    }

    static func processIsGone(_ pid: pid_t) -> Bool {
        kill(pid, 0) == -1 && errno == ESRCH
    }
}
