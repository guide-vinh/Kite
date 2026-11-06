/// Finds user folder names in paths: the name after `/Users/` and the two names after `/var/folders/` (also inside
/// `/private/var/folders/`). The prefix is kept, so a scrubbed path reads `/Users/xxxx/…` (brief T16 B1).
enum LiveScrubPathFinder {
    private static let prefixes = LiveScrubLimits.userPathPrefixes.map { (Array($0.prefix.utf8), $0.components) }

    static func matches(in bytes: [UInt8], mask: ControlSequenceMask) -> [LiveScrubMatch] {
        var matches: [LiveScrubMatch] = []
        for (prefix, components) in prefixes {
            var start = 0
            while let prefixEnd = ByteSearch.endOfFirstMatch(of: prefix, in: bytes, from: start) {
                matches += names(in: bytes, from: prefixEnd, components: components, mask: mask)
                start = prefixEnd
            }
        }
        return matches
    }

    /// Up to `components` folder names starting at `start`, each up to a `/` or a byte that cannot be in a name.
    private static func names(
        in bytes: [UInt8],
        from start: Int,
        components: Int,
        mask: ControlSequenceMask
    ) -> [LiveScrubMatch] {
        var matches: [LiveScrubMatch] = []
        var nameStart = start
        for _ in 0 ..< components {
            var end = nameStart
            while end < bytes.count, !mask.isMarked(end), LiveScrubBytes.isPathNameByte(bytes[end]) {
                end += 1
            }
            guard end > nameStart else {
                break
            }
            matches.append(LiveScrubMatch(range: nameStart ..< end, pattern: .userPath))
            guard end < bytes.count, bytes[end] == LiveScrubBytes.slash else {
                break
            }
            nameStart = end + 1
        }
        return matches
    }
}
