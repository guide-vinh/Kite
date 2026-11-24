import TerminalCore
@testable import TerminalKit
import Testing

/// `TerminalAgentOSCFilter` (step 50 follow-up f1): complete OSC 9 and 777 sequences are taken out of the output with
/// their payloads, also when split over chunks at any byte; every other byte passes unchanged and in order.
struct TerminalAgentOSCFilterTests {
    private static let escape = "\u{1B}"
    private static let bel = "\u{07}"
    private static let st = "\u{1B}\\"

    /// The output and the extracted (number, payload text) of `chunks` fed in order.
    private func run(_ chunks: [[UInt8]]) -> (output: [UInt8], extracted: [TerminalAgentOSCFilter.Extracted]) {
        var filter = TerminalAgentOSCFilter()
        var output: [UInt8] = []
        var extracted: [TerminalAgentOSCFilter.Extracted] = []
        for chunk in chunks {
            let filtered = filter.filter(chunk[...])
            output += filtered.output
            extracted += filtered.extracted
        }
        return (output, extracted)
    }

    private func run(_ text: String) -> (output: String, extracted: [TerminalAgentOSCFilter.Extracted]) {
        let result = run([Array(text.utf8)])
        return (String(decoding: result.output, as: UTF8.self), result.extracted)
    }

    private func extracted(_ number: Int, _ payload: String) -> TerminalAgentOSCFilter.Extracted {
        TerminalAgentOSCFilter.Extracted(number: number, payload: Array(payload.utf8))
    }

    @Test(arguments: [bel, st])
    func osc9And777AreTakenOutWithTheirPayloads(terminator: String) {
        let text = "a\(Self.escape)]9;C\u{1EA7}n b\u{1EA1}n\(terminator)b\(Self.escape)]777;notify;T;x; y\(terminator)c"
        let result = run(text)
        #expect(result.output == "abc")
        #expect(result.extracted == [extracted(9, "C\u{1EA7}n b\u{1EA1}n"), extracted(777, "notify;T;x; y")])
    }

    /// Look alike, but are not OSC 9 or 777: other numbers (titles, 99, 7777, 97), no `;`, a CSI, a lone ESC.
    @Test(arguments: [
        "\u{1B}]0;title\u{07}", "\u{1B}]2;ti\u{1EC7}u \u{1B}\\", "\u{1B}]99;x\u{07}", "\u{1B}]7777;x\u{07}",
        "\u{1B}]97;x\u{07}", "\u{1B}]9\u{07}", "\u{1B}[1;31m", "\u{1B}x", "\u{1B}]", "\u{1B}];x\u{07}",
    ])
    func otherSequencesPassUnchanged(sequence: String) {
        let result = run("a\(sequence)b")
        #expect(result.output == "a\(sequence)b")
        #expect(result.extracted.isEmpty)
    }

    /// Every split point, and 1-byte chunks, give the same output and payloads as the whole stream.
    @Test func splitsAtEveryByteGiveTheSameResult() {
        let stream = "x\u{1B}]9;\u{202E}Xong vi\u{1EC7}c \u{1F389}\u{1B}\\y\u{1B}]0;t\u{07}z\u{1B}]777;notify;\u{0110}\u{00E3};"
            + "ti\u{1EBF}ng Vi\u{1EC7}t\u{07}."
        let bytes = Array(stream.utf8)
        let whole = run([bytes])
        #expect(String(decoding: whole.output, as: UTF8.self) == "xy\u{1B}]0;t\u{07}z.")
        #expect(whole.extracted == [
            extracted(9, "\u{202E}Xong vi\u{1EC7}c \u{1F389}"), extracted(
                777,
                "notify;\u{0110}\u{00E3};ti\u{1EBF}ng Vi\u{1EC7}t"
            ),
        ])
        for cut in 1 ..< bytes.count {
            let split = run([Array(bytes[..<cut]), Array(bytes[cut...])])
            #expect(split.output == whole.output, "cut \(cut)")
            #expect(split.extracted == whole.extracted, "cut \(cut)")
        }
        let single = run(bytes.map { [$0] })
        #expect(single.output == whole.output)
        #expect(single.extracted == whole.extracted)
    }

    @Test func anOpenSequenceIsHeldForTheNextChunk() {
        var filter = TerminalAgentOSCFilter()
        let first = filter.filter(Array("ok\u{1B}]9;Vi".utf8)[...])
        #expect(first.output == Array("ok".utf8)[...])
        #expect(first.extracted.isEmpty)
        let second = filter.filter([0xE1, 0xBB, 0x87, 0x74, 0x07, 0x21][...]) // "ệt" BEL "!"
        #expect(second.output == Array("!".utf8)[...])
        #expect(second.extracted == [extracted(9, "Vi\u{1EC7}t")])
    }

    @Test func textWithoutEscapeIsReturnedAsIs() {
        var filter = TerminalAgentOSCFilter()
        let chunk = Array("plain text, \u{1EBF}".utf8)[...]
        let filtered = filter.filter(chunk)
        #expect(filtered.output == chunk)
        #expect(filtered.extracted.isEmpty)
    }

    /// C0 controls and DEL inside the payload are dropped, as the Kite engine's parser does (TE-PAR-04).
    @Test func controlsInsideThePayloadAreDropped() {
        let result = run("\u{1B}]9;ok\tnow\u{7F}!\u{07}")
        #expect(result.output.isEmpty)
        #expect(result.extracted == [extracted(9, "oknow!")])
    }

    /// CAN, SUB or an ESC that is not ST end the string unfinished: the held bytes pass on unchanged (SwiftTerm
    /// decides)
    /// and an OSC 9 that starts right after is still found.
    @Test(arguments: ["\u{18}", "\u{1A}", "\u{1B}[0m"])
    func anAbortedSequencePassesOn(abort: String) {
        let result = run("\u{1B}]9;half\(abort)\u{1B}]9;whole\u{07}")
        #expect(result.output == "\u{1B}]9;half\(abort)")
        #expect(result.extracted == [extracted(9, "whole")])
    }

    /// A sequence longer than the cap is passed on whole and in order, never held for good.
    @Test func anOverlongSequencePassesOn() {
        let body = String(repeating: "\u{1EC7}", count: TerminalKitLimits.maxHeldAgentOSCBytes / 3 + 1)
        let sequence = "\u{1B}]9;\(body)\u{07}"
        let result = run("a\(sequence)b")
        #expect(result.output == "a\(sequence)b")
        #expect(result.extracted.isEmpty)
    }

    /// The longest payload both engines read still fits the cap.
    @Test func aPayloadAtTheReadCapIsTakenOut() {
        let body = String(repeating: "x", count: TerminalLimits.maxOSCPayloadBytes - "notify;".utf8.count)
        let result = run("\u{1B}]777;notify;\(body)\u{1B}\\")
        #expect(result.output.isEmpty)
        #expect(result.extracted.count == 1)
    }
}
