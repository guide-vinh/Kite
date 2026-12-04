import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// CHATSEND: what the Chat composer's send writes to the pty, through each engine's REAL session (`insert(text:)`, then
/// `press(.returnKey)`) with bracketed paste on, as Claude Code sets it: one bracketed paste, then one CR. A message
/// with several lines stays one paste; ESC and other controls in it are removed, so it can neither end the paste early
/// nor act on the program; Stop is ESC alone. No process is started.
@MainActor
struct AgentPromptSubmitTests {
    private static let start = Array("\u{1B}[200~".utf8)
    private static let end = Array("\u{1B}[201~".utf8)
    private static let carriageReturn: [UInt8] = [0x0D]

    struct Case: CustomStringConvertible, Sendable {
        let name: String
        let message: String
        /// The text between the brackets, as sent.
        let inner: String

        var description: String {
            name
        }
    }

    nonisolated static let cases = [
        Case(name: "one line", message: "Fix the failing test", inner: "Fix the failing test"),
        Case(
            name: "several lines",
            message: "First line\nSecond line\r\nThird",
            inner: "First line\rSecond line\rThird"
        ),
        Case(name: "ESC and controls", message: "a\u{1B}[31mred\u{07}\u{03}\u{7F}b\tc", inner: "a[31mredb\tc"),
        Case(name: "early paste end", message: "x\u{1B}[201~\nrm -rf ~", inner: "x[201~\rrm -rf ~"),
        Case(name: "Vietnamese", message: "Sửa lỗi này", inner: "Sửa lỗi này"),
    ]

    @Test(arguments: cases)
    func kiteEngineSendsOnePasteThenReturn(_ testCase: Case) throws {
        let recorder = try KiteRecorder()
        recorder.session.insert(text: testCase.message)
        recorder.session.press(.returnKey)
        #expect(recorder.bytes == Self.expected(testCase))
        #expect(recorder.bytes.filter { $0 == 0x1B }.count == 2, "only the brackets' own ESCs")
    }

    @Test(arguments: cases)
    func swiftTermEngineSendsOnePasteThenReturn(_ testCase: Case) throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        harness.feed("\u{1B}[?2004h")
        harness.session.insert(text: testCase.message)
        harness.session.press(.returnKey)
        #expect(harness.bytes == Self.expected(testCase))
    }

    /// The composer pastes only while the program has bracketed paste on (else a paste of several lines asks first).
    @Test func bothEnginesReportTheBracketedPasteMode() throws {
        let recorder = try KiteRecorder()
        #expect(recorder.session.isBracketedPasteOn)
        recorder.session.engine.feed(Array("\u{1B}[?2004l".utf8))
        #expect(!recorder.session.isBracketedPasteOn)
        let harness = try TerminalInputHarness(mode: .legacy)
        #expect(!harness.session.isBracketedPasteOn)
        harness.feed("\u{1B}[?2004h")
        #expect(harness.session.isBracketedPasteOn)
    }

    @Test func stopIsEscapeAloneOnBothEngines() throws {
        let recorder = try KiteRecorder()
        recorder.session.press(.escape)
        #expect(recorder.bytes == [0x1B])
        let harness = try TerminalInputHarness(mode: .legacy)
        harness.session.press(.escape)
        #expect(harness.bytes == [0x1B])
    }

    private static func expected(_ testCase: Case) -> [UInt8] {
        start + Array(testCase.inner.utf8) + end + carriageReturn
    }

    /// A Kite engine session (never started) whose input exit records the bytes instead of writing them.
    @MainActor
    final class KiteRecorder {
        let session: KiteTerminalSession
        private(set) var bytes: [UInt8] = []

        init() throws {
            _ = NSApplication.shared
            let configuration = try TerminalTestSupport.isolatedConfiguration(
                directory: FileManager.default.temporaryDirectory, shell: nil
            )
            session = KiteSessionTestSupport.makeSession(configuration)
            session.engine.feed(Array("\u{1B}[?2004h".utf8))
            session.gridView.onInput = { [weak self] in self?.bytes += $0 }
        }
    }
}
