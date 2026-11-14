/// How a restored tab's saved output is cut for SwiftTerm, which parses on the main actor (fix round 2, N5): slices of
/// at most `TerminalKitLimits.maxRestoredFeedSliceBytes`, each ending after a line break when the window holds one,
/// else at a UTF-8 character boundary, so no slice splits a character. Pure.
enum SwiftTermRestoredFeed {
    private static let lineFeed = UInt8(ascii: "\n")
    /// UTF-8 continuation bytes are `10xxxxxx`.
    private static let continuationMask: UInt8 = 0b1100_0000
    private static let continuationBits: UInt8 = 0b1000_0000

    /// The slices of `bytes` in order (at least one for a non-empty input), together exactly `bytes`.
    static func slices(
        of bytes: [UInt8],
        maxBytes: Int = TerminalKitLimits.maxRestoredFeedSliceBytes
    ) -> [ArraySlice<UInt8>] {
        var slices: [ArraySlice<UInt8>] = []
        var start = bytes.startIndex
        while start < bytes.endIndex {
            let limit = min(start + max(maxBytes, 1), bytes.endIndex)
            slices.append(bytes[start ..< cut(bytes, from: start, limit: limit)])
            start = slices[slices.count - 1].endIndex
        }
        return slices
    }

    /// Where the slice from `start` ends: `limit` at the end of the bytes, else after the last line break before
    /// `limit`, else the last character boundary before it (never `start` itself).
    private static func cut(_ bytes: [UInt8], from start: Int, limit: Int) -> Int {
        guard limit < bytes.endIndex else {
            return limit
        }
        if let lineBreak = bytes[start ..< limit].lastIndex(of: lineFeed) {
            return lineBreak + 1
        }
        var end = limit
        while end > start + 1, bytes[end] & continuationMask == continuationBits {
            end -= 1
        }
        return end
    }
}
