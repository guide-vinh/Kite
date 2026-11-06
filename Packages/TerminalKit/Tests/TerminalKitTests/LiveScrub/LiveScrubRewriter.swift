import TerminalCore

/// Replaces matched ranges of a stream with placeholders that keep screen columns (brief T16 B1), and cuts the result
/// back into the stream's events.
///
/// - Overlapping or touching matches are merged into one range first.
/// - An ASCII range becomes the same number of `x`; otherwise each scalar becomes one `x` per display column of the
///   emulator's own width table (`UnicodeWidth`): `x` for width 1, `xx` for width 2, nothing for width 0.
/// - When a replacement changes the byte length, event boundaries move with the bytes: a replaced range that spans
///   two events lands whole in the event where it starts.
enum LiveScrubRewriter {
    static let placeholderByte = UInt8(ascii: "x")

    /// The stream with every match replaced.
    static func rewrite(_ bytes: [UInt8], matches: [LiveScrubMatch]) -> [UInt8] {
        Array(rewrite(parts: [bytes], matches: matches).joined())
    }

    /// `parts` (consecutive pieces of one stream, e.g. the output events) with every match of the concatenated stream
    /// replaced; the result has one entry per part (possibly empty).
    static func rewrite(parts: [[UInt8]], matches: [LiveScrubMatch]) -> [[UInt8]] {
        let stream = Array(parts.joined())
        let ranges = merged(matches.map(\.range))
        var result: [[UInt8]] = []
        var position = 0
        var rangeIndex = 0
        var partEnd = 0
        for part in parts {
            partEnd += part.count
            var bytes: [UInt8] = []
            while position < partEnd {
                if rangeIndex < ranges.count, ranges[rangeIndex].lowerBound == position {
                    bytes += placeholder(for: stream[ranges[rangeIndex]])
                    position = ranges[rangeIndex].upperBound
                    rangeIndex += 1
                } else {
                    bytes.append(stream[position])
                    position += 1
                }
            }
            result.append(bytes)
        }
        return result
    }

    /// The placeholder bytes of one replaced range.
    static func placeholder(for bytes: ArraySlice<UInt8>) -> [UInt8] {
        if bytes.allSatisfy({ $0 < LiveScrubBytes.firstNonASCII }) {
            return Array(repeating: placeholderByte, count: bytes.count)
        }
        let columns = String(decoding: bytes, as: UTF8.self).unicodeScalars.reduce(0) { total, scalar in
            total + UnicodeWidth.width(of: scalar)
        }
        return Array(repeating: placeholderByte, count: columns)
    }

    /// The ranges sorted, with overlapping and touching ranges joined.
    static func merged(_ ranges: [Range<Int>]) -> [Range<Int>] {
        var merged: [Range<Int>] = []
        for range in ranges.filter({ !$0.isEmpty }).sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = merged.last, range.lowerBound <= last.upperBound {
                merged[merged.count - 1] = last.lowerBound ..< max(last.upperBound, range.upperBound)
            } else {
                merged.append(range)
            }
        }
        return merged
    }
}
