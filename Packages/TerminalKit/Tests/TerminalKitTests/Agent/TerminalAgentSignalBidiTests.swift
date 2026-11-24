import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Step 50 X6 (x3a finding): an OSC 9 text holding U+202E RIGHT-TO-LEFT OVERRIDE (`E2 80 AE`) or Vietnamese whose
/// UTF-8 has a byte in 0x80–0x9F (`ệ` is `E1 BB 87`), fed whole and split at every byte, through each engine's own
/// output path. The bidi control is stripped and the signal fires once.
///
/// SwiftTerm (pinned v1.19.0, `EscapeSequenceParser.swift`) ends an OSC string when a chunk **starts** inside it with
/// a byte in 0x80–0x9F (its "anywhere" table reads 0x80–0x97 as C1 controls and 0x9C as ST), so a PTY read split right
/// before such a continuation byte lost the notification (x6, recorded as a known issue). Since step 50 follow-up f1
/// `KiteTerminalView` takes OSC 9 and 777 out whole before SwiftTerm parses (`TerminalAgentOSCFilter`): every split
/// signals on both engines.
@MainActor
struct TerminalAgentSignalBidiTests {
    private static let escape: UInt8 = 0x1B
    private static let bel: UInt8 = 0x07

    struct Case: Sendable, CustomTestStringConvertible {
        let body: String
        let expected: String
        var testDescription: String {
            expected
        }
    }

    nonisolated static let cases = [
        Case(body: "9;Run\u{202E}gnp.exe now", expected: "Rungnp.exe now"),
        Case(body: "9;\u{202E}Xong vi\u{1EC7}c\u{202C}", expected: "Xong vi\u{1EC7}c"),
    ]

    private static func bytes(_ testCase: Case, st: Bool) -> [UInt8] {
        [escape, UInt8(ascii: "]")] + Array(testCase.body.utf8) + (st ? [escape, UInt8(ascii: "\\")] : [bel])
            + Array("x".utf8)
    }

    private static func expected(_ testCase: Case) -> [TerminalAgentSignal] {
        [.attention(TerminalAgentMessage(title: nil, body: testCase.expected))]
    }

    private static func chunks(_ bytes: [UInt8], cut: Int?) -> [[UInt8]] {
        guard let cut else {
            return [bytes]
        }
        return [Array(bytes[..<cut]), Array(bytes[cut...])]
    }

    @Test(arguments: cases, [false, true])
    func swiftTermStripsTheControlAndSignals(_ testCase: Case, st: Bool) throws {
        let bytes = Self.bytes(testCase, st: st)
        for cut in [nil] + Array(1 ..< bytes.count) {
            let session = try TerminalTestSupport.makeSession(TerminalTestSupport.isolatedConfiguration(
                directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
            ))
            var signals: [TerminalAgentSignal] = []
            session.onAgentSignal = {
                if $0 != .output {
                    signals.append($0)
                }
            }
            for chunk in Self.chunks(bytes, cut: cut) {
                session.terminalView.dataReceived(slice: chunk[...])
            }
            #expect(signals == Self.expected(testCase), "cut \(String(describing: cut))")
        }
    }

    @Test(arguments: cases, [false, true])
    func kiteStripsTheControlAndSignals(_ testCase: Case, st: Bool) throws {
        let bytes = Self.bytes(testCase, st: st)
        for cut in [nil] + Array(1 ..< bytes.count) {
            let session = try KiteSessionTestSupport.makeSession(TerminalTestSupport.isolatedConfiguration(
                directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
            ))
            var signals: [TerminalAgentSignal] = []
            session.onAgentSignal = {
                if $0 != .output {
                    signals.append($0)
                }
            }
            for chunk in Self.chunks(bytes, cut: cut) {
                chunk.withUnsafeBytes { session.pump.deliver($0) }
                session.applyHostChanges()
            }
            #expect(signals == Self.expected(testCase), "cut \(String(describing: cut))")
        }
    }
}
