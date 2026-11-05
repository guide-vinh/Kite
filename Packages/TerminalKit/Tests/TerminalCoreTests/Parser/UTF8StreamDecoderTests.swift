@testable import TerminalCore
import Testing

/// The decoder on its own, byte by byte (TE-PAR-02, TE-PAR-03).
struct UTF8StreamDecoderTests {
    /// Decodes `bytes` and renders the output as scalars, with U+FFFD for each replacement.
    private func decodeAll(_ bytes: [UInt8], decoder: inout UTF8StreamDecoder) -> [Unicode.Scalar] {
        var output: [Unicode.Scalar] = []
        for byte in bytes {
            let result = decoder.decode(byte)
            output += Array(repeating: "\u{FFFD}", count: result.replacementCount)
            if let scalar = result.scalar {
                output.append(scalar)
            }
        }
        return output
    }

    @Test func decodesEveryLengthAndKeepsPartialState() {
        var decoder = UTF8StreamDecoder()
        let oneAndTwoBytes = decodeAll([0x41, 0xC3, 0xA9], decoder: &decoder)
        #expect(oneAndTwoBytes == ["A", "\u{E9}"])
        let firstHalf = decodeAll([0xE2, 0x82], decoder: &decoder)
        #expect(firstHalf.isEmpty)
        #expect(decoder.hasPendingSequence)
        #expect(decoder.pendingByteCount == 2)
        let secondHalf = decodeAll([0xAC], decoder: &decoder)
        #expect(secondHalf == ["\u{20AC}"])
        #expect(!decoder.hasPendingSequence)
        #expect(decoder == UTF8StreamDecoder())
    }

    @Test func boundaryScalarsOfEachLength() {
        let cases: [([UInt8], Unicode.Scalar)] = [
            ([0x7F], "\u{7F}"),
            ([0xC2, 0x80], "\u{80}"),
            ([0xDF, 0xBF], "\u{7FF}"),
            ([0xE0, 0xA0, 0x80], "\u{800}"),
            ([0xEE, 0x80, 0x80], "\u{E000}"),
            ([0xEF, 0xBF, 0xBF], "\u{FFFF}"),
            ([0xF0, 0x90, 0x80, 0x80], "\u{10000}"),
            ([0xF4, 0x8F, 0xBF, 0xBF], "\u{10FFFF}"),
        ]
        for (bytes, scalar) in cases {
            var decoder = UTF8StreamDecoder()
            let decoded = decodeAll(bytes, decoder: &decoder)
            #expect(decoded == [scalar], "\(bytes)")
        }
    }

    @Test func cutSubpartFollowedByInvalidByteGivesTwoReplacements() {
        var decoder = UTF8StreamDecoder()
        let partial = decodeAll([0xE1, 0x80], decoder: &decoder)
        #expect(partial.isEmpty)
        // <E1 80> ends at FF (one U+FFFD), and FF starts nothing (another).
        let result = decoder.decode(0xFF)
        #expect(result == UTF8DecodeResult(replacementCount: 2))
    }

    @Test func finishPendingSequenceReportsWhetherOneWasDropped() {
        var decoder = UTF8StreamDecoder()
        let droppedNothing = decoder.finishPendingSequence()
        #expect(!droppedNothing)
        let partial = decodeAll([0xF0, 0x9F, 0x98], decoder: &decoder)
        #expect(partial.isEmpty)
        #expect(decoder.pendingByteCount == 3)
        let droppedPartial = decoder.finishPendingSequence()
        #expect(droppedPartial)
        #expect(decoder.pendingByteCount == 0)
        let ascii = decodeAll([0x41], decoder: &decoder)
        #expect(ascii == ["A"])
    }

    @Test func everyLeadByteClass() {
        // Bytes that can never start a sequence: continuation bytes, C0, C1, F5–FF.
        let neverLead: [UInt8] = Array(0x80 ... 0xC1) + Array(0xF5 ... 0xFF)
        for byte in neverLead {
            var decoder = UTF8StreamDecoder()
            let result = decoder.decode(byte)
            #expect(result == UTF8DecodeResult(replacementCount: 1), "\(byte)")
            #expect(!decoder.hasPendingSequence)
        }
        for byte in UInt8(0xC2) ... 0xF4 {
            var decoder = UTF8StreamDecoder()
            let result = decoder.decode(byte)
            #expect(result == UTF8DecodeResult(), "\(byte)")
            #expect(decoder.hasPendingSequence)
        }
    }
}
