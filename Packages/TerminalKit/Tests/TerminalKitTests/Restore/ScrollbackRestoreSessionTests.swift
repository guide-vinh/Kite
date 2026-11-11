import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// A restored tab on both engines (brief 49 Peer 5, FR-TERM-25): the system `sh` in a temp HOME with no rc files
/// (`TerminalTestSupport.isolatedConfiguration`), started with `restoredScrollback`. The saved text shows above a dim
/// separator, the shell's prompt below it; sequences in the saved text do nothing (no bell, title, user input, mark).
@MainActor
struct ScrollbackRestoreSessionTests {
    enum Engine: String, CaseIterable, Sendable {
        case kite
        case swiftTerm
    }

    /// What the session reported while the restored text was fed and the shell started.
    private final class Calls {
        var bells = 0
        var inputs = 0
        var commands = 0
    }

    private static let esc = "\u{1B}"
    private static let saved = [
        "$ make test",
        "\(esc)]52;c;aGVsbG8=\u{07}\(esc)]0;owned\u{07}\(esc)]8;;https://example.invalid\u{07}Tiếng Việt 日本語\u{07}",
        "\(esc)]633;E;secret;nonce\u{07}\(esc)]133;A\u{07}done",
    ].joined(separator: "\n")

    /// When the restored text was saved (a fixed clock: 11 Nov 2026, 09:41 UTC), long before the test runs.
    private static let savedAt = Date(timeIntervalSince1970: 1_794_390_060)

    private static func configuration(in directory: URL, restored: String?) throws -> TerminalConfiguration {
        let base = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        return TerminalConfiguration(
            workingDirectory: base.workingDirectory, shellEnvironment: base.shellEnvironment,
            fontName: base.fontName, fontSize: base.fontSize, environmentOverrides: base.environmentOverrides,
            restoredScrollback: restored.map { TerminalSavedScrollback(text: $0, savedAt: savedAt) }
        )
    }

    /// A session of `engine`, wired by `prepare` (before anything is fed), then started.
    private static func start(
        _ engine: Engine,
        _ configuration: TerminalConfiguration,
        prepare: (any TerminalSession) -> Void = { _ in }
    ) async throws -> any TerminalSession {
        switch engine {
        case .kite:
            let session = KiteSessionTestSupport.makeSession(configuration)
            prepare(session)
            try await KiteSessionTestSupport.startAndWait(session)
            return session
        case .swiftTerm:
            let session = TerminalTestSupport.makeSession(configuration)
            prepare(session)
            try session.start()
            return session
        }
    }

    /// Polls `condition` on the main actor, at most `TerminalTestSupport.pollLimit` looks (as `waitUntil` does).
    private static func waitUntil(_ condition: () async -> Bool) async throws -> Bool {
        for _ in 0 ..< TerminalTestSupport.pollLimit {
            if await condition() {
                return true
            }
            try await Task.sleep(for: TerminalTestSupport.pollInterval)
        }
        return await condition()
    }

    /// The separator the sessions (both made with `en_US`) show: dated with the save time, not the restore time.
    private static var separatorLabel: String {
        TerminalRestoreStrings.separator(savedAt: savedAt, locale: Locale(identifier: "en_US"))
    }

    private static var separatorPrefix: String {
        String(separatorLabel.prefix { $0 != " " })
    }

    /// The exported lines once a line below the separator (the shell's prompt) appeared.
    private static func linesOncePromptShows(in session: any TerminalSession, separator: String) async throws
        -> [String]
    {
        var lines: [String] = []
        let shown = try await Self.waitUntil {
            lines = await session.scrollbackText(maxLines: 100, maxBytes: 100_000)
                .split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            guard let index = lines.firstIndex(where: { $0.hasPrefix(separator) }) else {
                return false
            }
            return index + 1 < lines.count
        }
        try #require(shown, "lines: \(lines.count)")
        return lines
    }

    @Test(arguments: Engine.allCases)
    func savedTextShowsAboveTheSeparatorAndThePrompt(engine: Engine) async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // Test cleanup only.
        let calls = Calls()
        let session = try await Self.start(engine, Self.configuration(in: directory, restored: Self.saved)) { session in
            session.onBell = { calls.bells += 1 }
            session.onUserInput = { calls.inputs += 1 }
            session.onShellCommand = { _ in calls.commands += 1 }
        }
        defer { session.terminate() }
        let separatorPrefix = Self.separatorPrefix
        let lines = try await Self.linesOncePromptShows(in: session, separator: separatorPrefix)
        let separator = try #require(lines.firstIndex { $0.hasPrefix(separatorPrefix) })
        #expect(lines[separator] == Self.separatorLabel, "the separator shows the time of the save")
        #expect(Self.separatorLabel.contains("2026"))
        #expect(Array(lines[..<separator]) == [
            "$ make test",
            "]52;c;aGVsbG8=]0;owned]8;;https://example.invalidTiếng Việt 日本語",
            "]633;E;secret;nonce]133;Adone",
        ])
        #expect(calls.bells == 0)
        #expect(calls.inputs == 0)
        #expect(calls.commands == 0)
        #expect(session.title == "sh")
        #expect(session.shellIntegrationStatus == .off)
    }

    @Test(arguments: Engine.allCases)
    func noRestoredTextShowsNoSeparator(engine: Engine) async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // Test cleanup only.
        let session = try await Self.start(engine, Self.configuration(in: directory, restored: "\u{1B}\u{07}\r"))
        defer { session.terminate() }
        let separatorPrefix = Self.separatorPrefix
        let prompted = try await Self.waitUntil {
            await !session.scrollbackText(maxLines: 10, maxBytes: 10000).isEmpty
        }
        #expect(prompted)
        let text = await session.scrollbackText(maxLines: 10, maxBytes: 10000)
        #expect(!text.contains(separatorPrefix))
    }
}
