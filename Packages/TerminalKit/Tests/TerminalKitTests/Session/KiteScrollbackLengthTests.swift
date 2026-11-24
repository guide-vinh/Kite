import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// The Settings scrollback length reaches open Kite engine tabs, as SwiftTerm tabs (`SwiftTermScrollbackLengthTests`,
/// brief KE-C item 3): a new session keeps that many lines; lowering it in an open tab trims the oldest lines now,
/// also under a view scrolled up into them; raising it keeps every line.
@MainActor
struct KiteScrollbackLengthTests {
    private static let settingLines = 3000
    private static let lowerLines = 1000
    private static let higherLines = 5000
    private static let fedLines = 4000
    private static let maxYields = 1000

    private func makeSession(scrollback: TerminalScrollbackLength?) throws -> KiteTerminalSession {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
        )
        let provider = KiteTerminalSessionProvider(
            loggerFactory: LoggerFactory(subsystem: "TerminalKitTests"),
            options: { KiteTerminalOptions(scrollbackLines: Self.settingLines) },
            scrollback: scrollback
        )
        return try #require(provider.makeSession(configuration: configuration) as? KiteTerminalSession)
    }

    private static func feedNumberedLines(_ engine: TerminalEngine, count: Int) {
        let lines = (1 ... count).map { "line \($0)\r\n" }.joined()
        engine.feed(Array(lines.utf8))
    }

    @Test func aNewSessionKeepsTheSettingsLength() throws {
        let session = try makeSession(scrollback: TerminalScrollbackLength(lines: Self.lowerLines))
        #expect(session.scrollbackLineLimit == Self.lowerLines)
    }

    @Test func withoutALengthTheSessionKeepsItsOptions() throws {
        let session = try makeSession(scrollback: nil)
        #expect(session.scrollbackLineLimit == Self.settingLines)
    }

    @Test func lowerLengthTrimsTheOpenTabNowAndHigherKeepsEverything() async throws {
        let length = TerminalScrollbackLength(lines: Self.settingLines)
        let session = try makeSession(scrollback: length)
        Self.feedNumberedLines(session.engine, count: Self.fedLines)
        #expect(session.engine.scrollbackCount == Self.settingLines)

        length.lines = Self.lowerLines
        await waitUntil { session.scrollbackLineLimit == Self.lowerLines }
        #expect(session.engine.scrollbackCount == Self.lowerLines)

        length.lines = Self.higherLines
        await waitUntil { session.scrollbackLineLimit == Self.higherLines }
        #expect(session.engine.scrollbackCount == Self.lowerLines)
        Self.feedNumberedLines(session.engine, count: Self.fedLines)
        #expect(session.engine.scrollbackCount == Self.higherLines)
    }

    @Test func aViewScrolledIntoTheDroppedLinesStopsAtTheOldestLineLeft() async throws {
        let length = TerminalScrollbackLength(lines: Self.settingLines)
        let session = try makeSession(scrollback: length)
        let view = session.gridView
        Self.feedNumberedLines(session.engine, count: Self.fedLines)
        view.renderNextFrame()
        view.scrollViewport(by: Self.settingLines)
        #expect(view.viewport.scrollOffset == Self.settingLines)

        length.lines = Self.lowerLines
        await waitUntil { session.scrollbackLineLimit == Self.lowerLines }
        view.renderNextFrame()
        #expect(view.viewport.lines.scrollbackCount == Self.lowerLines)
        #expect(view.viewport.scrollOffset == Self.lowerLines)
        #expect(view.viewport.topLine == view.viewport.lines.firstLineNumber)
    }

    /// Yields to the main actor until `condition` holds, at most `maxYields` times.
    private func waitUntil(_ condition: @MainActor () -> Bool) async {
        for _ in 0 ..< Self.maxYields where !condition() {
            await Task.yield()
        }
    }
}
