import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Step 50 follow-up f1: OSC 9 and 777 notifications with Vietnamese text (NFC and NFD), U+202E, emoji and `;` in the
/// body, BEL and ST, fed through each engine's own output path whole, split at every byte, and in 1-byte chunks. The
/// signal arrives once with the sanitized text, and the text around the OSC is on the screen unchanged. On SwiftTerm
/// this goes through `TerminalAgentOSCFilter` (its own parser lost the OSC at a read before a byte in 0x80–0x9F).
@MainActor
struct TerminalAgentSignalSplitTests {
    private static let escape: UInt8 = 0x1B
    private static let bel: UInt8 = 0x07
    private static let before = "tr\u{01B0}\u{1EDB}c "
    private static let after = " sau"

    struct Case: Sendable, CustomTestStringConvertible {
        let name: String
        let body: String
        let title: String?
        let expected: String
        var testDescription: String {
            name
        }
    }

    private nonisolated static let review = "C\u{1EA7}n b\u{1EA1}n duy\u{1EC7}t l\u{1EC7}nh"
    private nonisolated static let done = "\u{0110}\u{00E3} xong: ti\u{1EBF}ng Vi\u{1EC7}t c\u{00F3} d\u{1EA5}u"

    nonisolated static let cases: [Case] = [
        Case(name: "vi NFC", body: "9;" + review, title: nil, expected: review),
        Case(name: "vi NFD", body: "9;" + review.decomposedStringWithCanonicalMapping, title: nil, expected: review),
        Case(name: "777 vi NFC", body: "777;notify;Kite;" + done, title: "Kite", expected: done),
        Case(
            name: "777 vi NFD", body: "777;notify;Kite;" + done.decomposedStringWithCanonicalMapping, title: "Kite",
            expected: done
        ),
        Case(name: "bidi", body: "9;\u{202E}Xong vi\u{1EC7}c\u{202C}", title: nil, expected: "Xong vi\u{1EC7}c"),
        Case(
            name: "emoji",
            body: "9;Xong \u{1F389}\u{1F44D}\u{1F3FD}",
            title: nil,
            expected: "Xong \u{1F389}\u{1F44D}\u{1F3FD}"
        ),
        Case(name: "semicolons", body: "777;notify;M;a; b; \u{1EC7}", title: "M", expected: "a; b; \u{1EC7}"),
    ]

    private static func bytes(_ testCase: Case, st: Bool) -> [UInt8] {
        Array(before.utf8) + [escape, UInt8(ascii: "]")] + Array(testCase.body.utf8)
            + (st ? [escape, UInt8(ascii: "\\")] : [bel]) + Array(after.utf8)
    }

    private static func expected(_ testCase: Case) -> [TerminalAgentSignal] {
        [.attention(TerminalAgentMessage(title: testCase.title, body: testCase.expected))]
    }

    /// Whole, every two-chunk split, and 1-byte chunks.
    private static func feeds(_ bytes: [UInt8]) -> [(String, [[UInt8]])] {
        [("whole", [bytes])] + (1 ..< bytes.count).map { ("cut \($0)", [Array(bytes[..<$0]), Array(bytes[$0...])]) }
            + [("1-byte chunks", bytes.map { [$0] })]
    }

    private static func line(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespaces)
    }

    // MARK: SwiftTerm

    private func swiftTermLine(_ view: KiteTerminalView) -> String {
        let terminal = view.getTerminal()
        let cells = (0 ..< terminal.cols).map { terminal.getCharacter(col: $0, row: 0) ?? " " }
        return Self.line(String(cells.map { $0 == "\0" ? " " : $0 })) // An empty SwiftTerm cell reads as NUL.
    }

    @Test(arguments: cases, [false, true])
    func swiftTermSignalsOnceAtEverySplit(_ testCase: Case, st: Bool) async throws {
        for (name, chunks) in Self.feeds(Self.bytes(testCase, st: st)) {
            let session = try TerminalTestSupport.makeSession(TerminalTestSupport.isolatedConfiguration(
                directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
            ))
            var signals: [TerminalAgentSignal] = []
            session.onAgentSignal = {
                if $0 != .output {
                    signals.append($0)
                }
            }
            for chunk in chunks {
                session.terminalView.dataReceived(slice: chunk[...])
            }
            #expect(signals == Self.expected(testCase), "\(name)")
            #expect(swiftTermLine(session.terminalView) == Self.line(Self.before + Self.after), "\(name)")
            await Task.yield() // Each feed is a fresh session: let other suites' main-actor work run in between.
        }
    }

    /// A notification alone in its chunk (nothing printed around it) still arrives at once.
    @Test func swiftTermSignalsAnOSCAloneInItsChunk() throws {
        let session = try TerminalTestSupport.makeSession(TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
        ))
        var signals: [TerminalAgentSignal] = []
        session.onAgentSignal = { signals.append($0) }
        let osc = [Self.escape, UInt8(ascii: "]")] + Array(("9;" + Self.review).utf8) + [Self.bel]
        session.terminalView.dataReceived(slice: osc[...])
        #expect(signals == [.attention(TerminalAgentMessage(title: nil, body: Self.review)), .output])
    }

    // MARK: Kite terminal

    private func kiteLine(_ session: KiteTerminalSession) -> String {
        Self.line(KiteSessionTestSupport.screenLines(of: session.gridView).first ?? "")
    }

    @Test(arguments: cases, [false, true])
    func kiteSignalsOnceAtEverySplit(_ testCase: Case, st: Bool) async throws {
        for (name, chunks) in Self.feeds(Self.bytes(testCase, st: st)) {
            let session = try KiteSessionTestSupport.makeSession(TerminalTestSupport.isolatedConfiguration(
                directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
            ))
            session.gridView.frame = NSRect(origin: .zero, size: KiteSessionTestSupport.viewSize)
            var signals: [TerminalAgentSignal] = []
            session.onAgentSignal = {
                if $0 != .output {
                    signals.append($0)
                }
            }
            for chunk in chunks {
                chunk.withUnsafeBytes { session.pump.deliver($0) }
                session.applyHostChanges()
            }
            #expect(signals == Self.expected(testCase), "\(name)")
            #expect(kiteLine(session) == Self.line(Self.before + Self.after), "\(name)")
            await Task.yield() // As above.
        }
    }
}
