/// Marks the bytes of a stream that belong to controls (C0, DEL) and to the fixed parts of escape sequences (ECMA-48:
/// `ESC` + intermediates + final, `CSI` + parameters + intermediates + final, and the introducers of OSC, DCS, SOS, PM
/// and APC). String payloads stay unmarked, so a token inside an OSC 52 or OSC 8 payload is still found.
///
/// The pattern scanners stop at a marked byte: a long run or a mail address never swallows the final byte of a CSI
/// (`ESC [ 1 m` before `Abc…`), so scrubbing ordinary text keeps every sequence intact. Given secrets do not use the
/// mask (brief T16 B1: the structure check must reject a secret that sits inside a sequence).
struct ControlSequenceMask {
    private static let csiIntroducer = UInt8(ascii: "[")
    private static let stringIntroducers = Set("]PX^_".utf8)
    private static let parameterBytes = UInt8(0x30) ... UInt8(0x3F)
    private static let intermediateBytes = UInt8(0x20) ... UInt8(0x2F)
    private static let csiFinalBytes = UInt8(0x40) ... UInt8(0x7E)
    private static let escFinalBytes = UInt8(0x30) ... UInt8(0x7E)

    private(set) var marked: [Bool]

    init(_ bytes: [UInt8]) {
        marked = Array(repeating: false, count: bytes.count)
        var index = 0
        while index < bytes.count {
            if bytes[index] == LiveScrubBytes.escape {
                index = markEscape(in: bytes, from: index)
            } else {
                marked[index] = LiveScrubBytes.isControl(bytes[index])
                index += 1
            }
        }
    }

    /// True when the byte at `index` is part of a control or sequence (false outside the stream).
    func isMarked(_ index: Int) -> Bool {
        marked.indices.contains(index) && marked[index]
    }

    /// Marks the sequence starting with `ESC` at `start`; returns the index after it.
    private mutating func markEscape(in bytes: [UInt8], from start: Int) -> Int {
        marked[start] = true
        var index = start + 1
        guard index < bytes.count else {
            return index
        }
        let introducer = bytes[index]
        if Self.stringIntroducers.contains(introducer) {
            marked[index] = true
            return index + 1
        }
        let isCSI = introducer == Self.csiIntroducer
        if isCSI {
            marked[index] = true
            index += 1
            index = markWhile(Self.parameterBytes, in: bytes, from: index)
        }
        index = markWhile(Self.intermediateBytes, in: bytes, from: index)
        let finals = isCSI ? Self.csiFinalBytes : Self.escFinalBytes
        if index < bytes.count, finals.contains(bytes[index]) {
            marked[index] = true
            index += 1
        }
        return index
    }

    private mutating func markWhile(_ range: ClosedRange<UInt8>, in bytes: [UInt8], from start: Int) -> Int {
        var index = start
        while index < bytes.count, range.contains(bytes[index]) {
            marked[index] = true
            index += 1
        }
        return index
    }
}
