import AppKit
import CoreKit
import Foundation
import SwiftTerm
@testable import TerminalKit
import Testing

/// Step 50 A3: real bytes through each engine's own output path to `onAgentSignal` (SwiftTerm: `dataReceived`, as the
/// PTY delivers; Kite's terminal: the output pump and the wake). Each case is fed whole and split at every byte, with
/// BEL and with ST. SwiftTerm's own progress bar never shows (Supervisor decision 2): a bare SwiftTerm view shows it
/// for the same bytes, so the check can see it.
@MainActor
@Suite(.mainActorHeavy)
struct TerminalAgentSignalEngineTests {
    private static let escape: UInt8 = 0x1B
    private static let bel: UInt8 = 0x07

    private static func osc(_ body: String, st: Bool) -> [UInt8] {
        [escape, UInt8(ascii: "]")] + Array(body.utf8) + (st ? [escape, UInt8(ascii: "\\")] : [bel])
    }

    struct Case: Sendable, CustomTestStringConvertible {
        let body: String
        let expected: TerminalAgentSignal?
        var testDescription: String {
            body
        }
    }

    nonisolated static let cases: [Case] = [
        Case(body: "9;4;1;42", expected: .progress(.set(percent: 42))),
        Case(body: "9;4;3", expected: .progress(.indeterminate)),
        Case(body: "9;4;0", expected: .progress(.remove)),
        Case(body: "9;4;2;7", expected: .progress(.error(percent: 7))),
        Case(body: "9;4;4", expected: .progress(.warning(percent: nil))),
        Case(body: "9;4;7;1", expected: nil),
        Case(
            body: "9;Approve the edit?",
            expected: .attention(TerminalAgentMessage(title: nil, body: "Approve the edit?"))
        ),
        Case(
            body: "777;notify;Meadow;Done; all; good",
            expected: .attention(TerminalAgentMessage(title: "Meadow", body: "Done; all; good"))
        ),
        Case(
            body: "9;caf\u{E9}   ok  now",
            expected: .attention(TerminalAgentMessage(title: nil, body: "café ok now"))
        ),
    ]

    /// The signals other than `.output`.
    private final class Recorder {
        var signals: [TerminalAgentSignal] = []
        var outputs = 0

        func record(_ signal: TerminalAgentSignal) {
            if signal == .output {
                outputs += 1
            } else {
                signals.append(signal)
            }
        }
    }

    private static func chunks(_ bytes: [UInt8], cut: Int?) -> [[UInt8]] {
        guard let cut else {
            return [bytes]
        }
        return [Array(bytes[..<cut]), Array(bytes[cut...])]
    }

    // MARK: SwiftTerm

    private func swiftTermSession() throws -> SwiftTermSession {
        try TerminalTestSupport.makeSession(TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
        ))
    }

    @Test(arguments: cases, [false, true])
    func swiftTermSignals(_ testCase: Case, st: Bool) throws {
        let bytes = Self.osc(testCase.body, st: st) + Array("x".utf8)
        for cut in [nil] + Array(1 ..< bytes.count) {
            let session = try swiftTermSession()
            let recorder = Recorder()
            session.onAgentSignal = { recorder.record($0) }
            for chunk in Self.chunks(bytes, cut: cut) {
                session.terminalView.dataReceived(slice: chunk[...])
            }
            #expect(recorder.signals == (testCase.expected.map { [$0] } ?? []), "cut \(String(describing: cut))")
            // A chunk that ends inside `ESC \\` is held by the view's kitty filter until the next one: 1 or 2.
            #expect((1 ... (cut == nil ? 1 : 2)).contains(recorder.outputs))
        }
    }

    @Test func swiftTermNeverShowsItsProgressBar() throws {
        let progress = Self.osc("9;4;1;60", st: false) + Self.osc("9;4;3", st: true)
        let bare = TerminalView(frame: NSRect(x: 0, y: 0, width: 600, height: 300))
        bare.feed(byteArray: progress[...])
        #expect(Self.visibleProgressBars(in: bare) == 1, "the check sees SwiftTerm's own bar")

        let session = try swiftTermSession()
        session.terminalView.frame = NSRect(x: 0, y: 0, width: 600, height: 300)
        session.terminalView.dataReceived(slice: progress[...])
        #expect(Self.progressBars(in: session.terminalView) >= 1, "the bar view exists")
        #expect(Self.visibleProgressBars(in: session.terminalView) == 0)
    }

    private static func progressBars(in view: NSView) -> Int {
        view.subviews.filter { String(describing: type(of: $0)).contains("ProgressBar") }.count
    }

    private static func visibleProgressBars(in view: NSView) -> Int {
        view.subviews.filter { String(describing: type(of: $0)).contains("ProgressBar") && !$0.isHidden }.count
    }

    // MARK: Kite terminal

    private func kiteSession() throws -> KiteTerminalSession {
        try KiteSessionTestSupport.makeSession(TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
        ))
    }

    private func deliver(_ bytes: [UInt8], to session: KiteTerminalSession) {
        bytes.withUnsafeBytes { session.pump.deliver($0) }
        session.applyHostChanges()
    }

    @Test(arguments: cases, [false, true])
    func kiteSignals(_ testCase: Case, st: Bool) throws {
        let bytes = Self.osc(testCase.body, st: st) + Array("x".utf8)
        for cut in [nil] + Array(1 ..< bytes.count) {
            let session = try kiteSession()
            let recorder = Recorder()
            session.onAgentSignal = { recorder.record($0) }
            for chunk in Self.chunks(bytes, cut: cut) {
                deliver(chunk, to: session)
            }
            #expect(recorder.signals == (testCase.expected.map { [$0] } ?? []), "cut \(String(describing: cut))")
            #expect(recorder.outputs == (cut == nil ? 1 : 2))
        }
    }

    @Test func kiteSignalsOfOneWakeKeepTheirOrder() throws {
        let session = try kiteSession()
        let recorder = Recorder()
        session.onAgentSignal = { recorder.record($0) }
        deliver(
            Self.osc("9;4;3", st: false) + Self.osc("9;Need you", st: true) + Self.osc("9;4;0", st: false),
            to: session
        )
        #expect(recorder.signals == [
            .progress(.indeterminate), .attention(TerminalAgentMessage(title: nil, body: "Need you")),
            .progress(.remove),
        ])
        #expect(recorder.outputs == 1)
    }

    @Test func kiteBellOfAnOSCIsNoBell() throws {
        let session = try kiteSession()
        var bells = 0
        session.onBell = { bells += 1 }
        deliver(Self.osc("9;hello", st: false), to: session)
        #expect(bells == 0)
    }
}
