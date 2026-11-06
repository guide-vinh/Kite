/// Finds PEM private-key bodies and long mixed runs of the base64 alphabet (brief T16 B1).
enum LiveScrubKeyFinder {
    private static let pemBegin = Array("-----BEGIN ".utf8)
    private static let pemKeyEnd = Array("PRIVATE KEY-----".utf8)
    private static let pemEnd = Array("-----END ".utf8)

    /// The base64 bytes between a `-----BEGIN … PRIVATE KEY-----` header and its `-----END ` (or the end of the
    /// stream), as runs: line breaks and other bytes between them are kept, so the line structure stays. The header
    /// and footer lines are not secret and stay.
    static func privateKeys(in bytes: [UInt8], mask: ControlSequenceMask) -> [LiveScrubMatch] {
        var matches: [LiveScrubMatch] = []
        var start = 0
        while let beginEnd = ByteSearch.endOfFirstMatch(of: pemBegin, in: bytes, from: start) {
            start = beginEnd
            let window = Array(bytes[beginEnd ..< min(bytes.count, beginEnd + LiveScrubLimits.pemHeaderLength)])
            guard let headerEnd = ByteSearch.endOfFirstMatch(of: pemKeyEnd, in: window) else {
                continue
            }
            let bodyStart = beginEnd + headerEnd
            let bodyEnd = ByteSearch.endOfFirstMatch(of: pemEnd, in: bytes, from: bodyStart)
                .map { $0 - pemEnd.count } ?? bytes.count
            matches += base64Runs(in: bytes, range: bodyStart ..< bodyEnd, mask: mask)
                .map { LiveScrubMatch(range: $0, pattern: .privateKey) }
            start = bodyEnd
        }
        return matches
    }

    /// Runs of at least `LiveScrubLimits.longRunLength` bytes of `[A-Za-z0-9+/_=-]` that contain an upper-case
    /// letter, a lower-case letter and a digit. Plain lower-case hex (git hashes) and words are kept.
    static func longRuns(in bytes: [UInt8], mask: ControlSequenceMask) -> [LiveScrubMatch] {
        var matches: [LiveScrubMatch] = []
        var start = 0
        while start < bytes.count {
            guard !mask.isMarked(start), LiveScrubBytes.isRunByte(bytes[start]) else {
                start += 1
                continue
            }
            var end = start
            while end < bytes.count, !mask.isMarked(end), LiveScrubBytes.isRunByte(bytes[end]) {
                end += 1
            }
            if end - start >= LiveScrubLimits.longRunLength, isMixed(bytes[start ..< end]) {
                matches.append(LiveScrubMatch(range: start ..< end, pattern: .longRun))
            }
            start = end
        }
        return matches
    }

    private static func isMixed(_ run: ArraySlice<UInt8>) -> Bool {
        run.contains(where: LiveScrubBytes.isUpper) && run.contains(where: LiveScrubBytes.isLower)
            && run.contains(where: LiveScrubBytes.isDigit)
    }

    /// The runs of base64 bytes inside `range`.
    private static func base64Runs(in bytes: [UInt8], range: Range<Int>, mask: ControlSequenceMask) -> [Range<Int>] {
        var runs: [Range<Int>] = []
        var index = range.lowerBound
        while index < range.upperBound {
            guard !mask.isMarked(index), LiveScrubBytes.isBase64Byte(bytes[index]) else {
                index += 1
                continue
            }
            let runStart = index
            while index < range.upperBound, !mask.isMarked(index), LiveScrubBytes.isBase64Byte(bytes[index]) {
                index += 1
            }
            runs.append(runStart ..< index)
        }
        return runs
    }
}
