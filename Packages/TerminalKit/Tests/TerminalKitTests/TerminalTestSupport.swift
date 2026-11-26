import AppKit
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
    /// Looks a main-actor polling wait takes before it gives up: `processTimeout` worth of `pollInterval`s.
    static let pollLimit = Int(processTimeout / pollInterval)
    /// How long to keep watching for a (wrong) second `onExit` call.
    static let settleInterval: Duration = .milliseconds(500)
    /// How long a test's `sleep` runs as "the running command" in a real shell. Far longer than the suites' 1 min
    /// `.timeLimit` (`ObservedChange.hangGuard`), so it can never end by itself while the test may still look at it:
    /// in a full parallel run one look of a wait was measured at 27 s, and a 30 s `sleep` had ended before the test
    /// saw it (brief 50-peer-x2b item 4). The test always ends it (⌃C, `terminate()`, or the PTY hang-up).
    nonisolated static let runningCommandSeconds = 120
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

    /// Uses a spy link opener, so no test can open a URL with `NSWorkspace`. `resizeClock`: the resize throttle's
    /// clock (a `ManualResizeClock` for the resize tests).
    static func makeSession(
        _ configuration: TerminalConfiguration,
        linkOpener: SpyLinkOpener = SpyLinkOpener(),
        resizeClock: TerminalResizeClock = .live
    ) -> SwiftTermSession {
        let session = SwiftTermSession(
            configuration: configuration,
            logger: logger,
            locale: Locale(identifier: "en_US"),
            localeAvailability: .live(),
            linkOpener: linkOpener,
            foregroundInspector: LibprocForegroundProcessInspector(),
            openFileInEditor: nil,
            linkWorkspace: NSWorkspace.shared,
            resizeClock: resizeClock
        )
        ScrollerStylePin.pin(session.terminalView)
        return session
    }

    /// Polls on the main actor (which lets the main queue deliver SwiftTerm's callbacks) until `condition`, looking at
    /// most `pollLimit` times. The budget counts the waiter's own looks, not wall time: each look waits its turn on
    /// the main actor, behind everything queued there before it (the event being waited for included), so a main
    /// actor kept busy by other tests delays the wait but cannot use up its budget (brief T18, Fix round 4).
    static func waitUntil(_ condition: () -> Bool) async throws -> Bool {
        for _ in 0 ..< pollLimit {
            if condition() {
                return true
            }
            try await Task.sleep(for: pollInterval)
        }
        return condition()
    }

    static func processIsGone(_ pid: pid_t) -> Bool {
        kill(pid, 0) == -1 && errno == ESRCH
    }
}
