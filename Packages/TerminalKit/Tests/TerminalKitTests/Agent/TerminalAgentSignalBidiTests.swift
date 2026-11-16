import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Step 50 X6 (x3a finding): an OSC 9 text holding U+202E RIGHT-TO-LEFT OVERRIDE (`E2 80 AE`) or Vietnamese whose
/// UTF-8 has a byte in 0x80–0x9F (`ệ` is `E1 BB 87`), fed whole and split at every byte, through each engine's own
/// output path. The bidi control is stripped and the signal fires once.
///
/// Known defect on SwiftTerm (pinned v1.19.0, `EscapeSequenceParser.swift`): inside an OSC string the parser's
/// `oscPut` loop takes every byte ≥ 0x20 up to the end of the chunk, but a chunk that **starts** in the OSC string
/// with a byte in 0x80–0x9F goes through the transition table, whose "anywhere" rules read 0x80–0x8F and 0x90–0x97
/// as C1 controls (`execute`, next state `ground`) and 0x9C as ST: the OSC ends there and its handler never runs. So
/// when a PTY read happens to split the text right before such a continuation byte, the notification is lost (once
/// in x3a's early run). The Kite engine decodes UTF-8 before it parses and is not affected.
@MainActor
struct TerminalAgentSignalBidiTests {
    private static let escape: UInt8 = 0x1B
    private static let bel: UInt8 = 0x07
    /// The byte range SwiftTerm's table reads as C1 controls (and ST) in any state.
    private static let c1Range: ClosedRange<UInt8> = 0x80 ... 0x9F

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
            let splitsBeforeC1 = cut.map { Self.c1Range.contains(bytes[$0]) } ?? false
            withKnownIssue("SwiftTerm ends the OSC at a chunk that starts with byte 0x80–0x9F (cut \(cut ?? 0))") {
                #expect(signals == Self.expected(testCase), "cut \(String(describing: cut))")
            } when: {
                splitsBeforeC1
            }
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
