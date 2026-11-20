import AppKit
import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// DEC mode 2031 on a Kite session (brief KX-04): with the mode set, a theme change that flips dark ↔ light sends
/// one `CSI ? 997 ; 1|2 n` to the PTY at once; a theme change with the same darkness, or any change without the
/// mode, sends nothing.
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct KiteSessionColorSchemeTests {
    private static let setMode = Array("\u{1B}[?2031h".utf8)
    private static let resetMode = Array("\u{1B}[?2031l".utf8)
    private static let lightReport = Array("\u{1B}[?997;2n".utf8)
    private static let darkReport = Array("\u{1B}[?997;1n".utf8)

    private static func unstartedSession(in directory: URL) throws -> KiteTerminalSession {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        return KiteSessionTestSupport.makeSession(configuration)
    }

    /// Kite Sky dark with its background one step lighter: a different theme, still dark.
    private static func otherDarkTheme() throws -> TerminalTheme {
        let base = try KiteSkyTheme.theme(.dark)
        let step = 1 / TerminalRGB.channelMax
        let background = CoreKit.TerminalColor(
            red: min(base.background.red + step, 1), green: base.background.green, blue: base.background.blue
        )
        return TerminalTheme(
            foreground: base.foreground, background: background, cursor: base.cursor,
            selection: base.selection, ansi: base.ansi
        )
    }

    /// Before the writer is attached, the report waits in the pump in order (what `attach` sends first).
    @Test func flipWithTheModeSetQueuesOneReport() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try Self.unstartedSession(in: directory)
        let dark = try KiteSkyTheme.theme(.dark)
        let otherDark = try Self.otherDarkTheme()
        #expect(TerminalRenderColors(theme: otherDark).reportColors != TerminalRenderColors(theme: dark).reportColors)
        session.apply(theme: dark)
        session.engine.feed(Self.setMode)
        #expect(session.engine.modes.colorSchemeReporting)

        session.apply(theme: otherDark)
        #expect(session.pump.waitingReplies.bytes.isEmpty, "same darkness: no report")
        try session.apply(theme: KiteSkyTheme.theme(.light))
        #expect(session.pump.waitingReplies.bytes == Self.lightReport)
        session.apply(theme: dark)
        #expect(session.pump.waitingReplies.bytes == Self.lightReport + Self.darkReport)
        #expect(session.engine.takeReplies().isEmpty, "the pump took the reports")
    }

    @Test func flipWithoutTheModeSendsNothing() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try Self.unstartedSession(in: directory)
        try session.apply(theme: KiteSkyTheme.theme(.dark))
        session.engine.feed(Self.setMode + Self.resetMode)
        try session.apply(theme: KiteSkyTheme.theme(.light))
        try session.apply(theme: KiteSkyTheme.theme(.dark))
        #expect(session.pump.waitingReplies.bytes.isEmpty)
        #expect(session.engine.takeReplies().isEmpty)
    }

    /// End to end on the system `sh`: a program sets 2031 and reads exactly one report's bytes, blocking. Kite
    /// switches to another dark theme (no report), then to the light theme; the program must read the light report,
    /// so a report for the same-darkness change, which would arrive first, fails the test.
    @Test func runningProgramReadsTheReportOfAFlip() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        session.gridView.setFrameSize(KiteSessionTestSupport.viewSize)
        try await KiteSessionTestSupport.startAndWait(session)
        try session.apply(theme: KiteSkyTheme.theme(.dark))

        let physical = try TerminalTestSupport.physicalPath(of: directory)
        let reply = directory.appending(path: "reply")
        let done = directory.appending(path: "done")
        KiteSessionTestSupport.type(
            "stty -echo -icanon min 1 time 0; printf '\\033[?2031h'; "
                + "dd bs=1 count=\(Self.lightReport.count) of='\(physical)/reply' 2>/dev/null; stty sane; "
                + "printf '\\033[?2031l'; : > '\(physical)/done'",
            into: session
        )
        let modeSet = try await TerminalTestSupport.waitUntil { session.engine.modes.colorSchemeReporting }
        try #require(modeSet)
        try session.apply(theme: Self.otherDarkTheme())
        try session.apply(theme: KiteSkyTheme.theme(.light))
        let finished = try await TerminalTestSupport.waitUntil {
            FileManager.default.fileExists(atPath: done.path(percentEncoded: false))
        }
        #expect(finished)
        #expect(try Array(Data(contentsOf: reply)) == Self.lightReport)
    }
}
