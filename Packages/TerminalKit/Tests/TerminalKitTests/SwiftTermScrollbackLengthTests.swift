import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// The Settings scrollback length reaches SwiftTerm sessions: a new session made by `SwiftTermSessionProvider` keeps
/// that many lines, and an open session follows a change (before the fix SwiftTerm kept its own 500 lines).
@MainActor
struct SwiftTermScrollbackLengthTests {
    private static let settingLines = 20000
    private static let changedLines = 30000
    private static let swiftTermOwnDefault = 500
    private static let maxYields = 1000

    private func makeSession(scrollback: TerminalScrollbackLength?) throws -> SwiftTermSession {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
        )
        let provider = SwiftTermSessionProvider(
            loggerFactory: LoggerFactory(subsystem: "TerminalKitTests"),
            scrollback: scrollback
        )
        return try #require(provider.makeSession(configuration: configuration) as? SwiftTermSession)
    }

    @Test func aNewSessionKeepsTheSettingsLength() throws {
        let session = try makeSession(scrollback: TerminalScrollbackLength(lines: Self.settingLines))
        #expect(session.scrollbackLineLimit == Self.settingLines)
    }

    @Test func withoutALengthSwiftTermKeepsItsOwnDefault() throws {
        let session = try makeSession(scrollback: nil)
        #expect(session.scrollbackLineLimit == Self.swiftTermOwnDefault)
    }

    @Test func anOpenSessionFollowsAChange() async throws {
        let length = TerminalScrollbackLength(lines: Self.settingLines)
        let session = try makeSession(scrollback: length)
        length.lines = Self.changedLines
        await waitUntil { session.scrollbackLineLimit == Self.changedLines }
        #expect(session.scrollbackLineLimit == Self.changedLines)
        length.lines = Self.settingLines
        await waitUntil { session.scrollbackLineLimit == Self.settingLines }
        #expect(session.scrollbackLineLimit == Self.settingLines)
    }

    @Test func theLengthIsClampedToTheSettingsRange() {
        let length = TerminalScrollbackLength(lines: 1)
        #expect(length.lines == KiteTerminalOptions.scrollbackLineRange.lowerBound)
        length.lines = Int.max
        #expect(length.lines == KiteTerminalOptions.scrollbackLineRange.upperBound)
    }

    /// Yields to the main actor until `condition` holds, at most `maxYields` times.
    private func waitUntil(_ condition: @MainActor () -> Bool) async {
        for _ in 0 ..< Self.maxYields where !condition() {
            await Task.yield()
        }
    }
}
