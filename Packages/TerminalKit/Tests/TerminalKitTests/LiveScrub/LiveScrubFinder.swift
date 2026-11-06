/// Every range of a byte stream the live-recording scrubber must replace (brief T16 B1): given secrets anywhere (even
/// inside a sequence, which the structure check then rejects), and the patterns (mail addresses, user paths, tokens,
/// PEM bodies, long mixed runs) outside the fixed parts of controls and sequences (`ControlSequenceMask`).
struct LiveScrubFinder: Sendable {
    /// The usable secrets as bytes, longest first (ties in byte order).
    let secrets: [[UInt8]]

    /// Secrets shorter than `RecordingLimits.minimumSecretLength` bytes are ignored: they would scrub ordinary text.
    init(secrets: [String]) {
        let usable = Set(secrets.map { Array($0.utf8) }.filter { $0.count >= RecordingLimits.minimumSecretLength })
        self.secrets = usable.sorted { left, right in
            left.count == right.count ? left.lexicographicallyPrecedes(right) : left.count > right.count
        }
    }

    /// Every match, possibly overlapping, in no particular order.
    func matches(in bytes: [UInt8]) -> [LiveScrubMatch] {
        let mask = ControlSequenceMask(bytes)
        return secretMatches(in: bytes)
            + mailMatches(in: bytes, mask: mask)
            + LiveScrubPathFinder.matches(in: bytes, mask: mask)
            + tokenMatches(in: bytes, mask: mask)
            + LiveScrubKeyFinder.privateKeys(in: bytes, mask: mask)
            + LiveScrubKeyFinder.longRuns(in: bytes, mask: mask)
    }

    private func secretMatches(in bytes: [UInt8]) -> [LiveScrubMatch] {
        var matches: [LiveScrubMatch] = []
        for secret in secrets {
            var start = 0
            while let end = ByteSearch.endOfFirstMatch(of: secret, in: bytes, from: start) {
                matches.append(LiveScrubMatch(range: (end - secret.count) ..< end, pattern: .secret))
                start = end - secret.count + 1
            }
        }
        return matches
    }

    /// Mail addresses; a local part never starts inside a sequence (`ESC [ 1 m jane@…` keeps the `m`).
    private func mailMatches(in bytes: [UInt8], mask: ControlSequenceMask) -> [LiveScrubMatch] {
        MailAddressScanner.ranges(in: bytes).map { range in
            var start = range.lowerBound
            for index in range where mask.isMarked(index) {
                start = index + 1
            }
            return LiveScrubMatch(range: min(start, range.upperBound) ..< range.upperBound, pattern: .mailAddress)
        }.filter { !$0.range.isEmpty }
    }

    private func tokenMatches(in bytes: [UInt8], mask: ControlSequenceMask) -> [LiveScrubMatch] {
        var matches: [LiveScrubMatch] = []
        var offset = 0
        while offset < bytes.count {
            let isWordStart = offset == 0 || mask.isMarked(offset - 1) || !LiveScrubBytes.isWordByte(bytes[offset - 1])
            if isWordStart, !mask.isMarked(offset),
               let match = LiveScrubTokenRule.all.lazy.compactMap({ $0.match(in: bytes, at: offset, mask: mask) }).first
            {
                matches.append(match)
                offset = match.range.upperBound
            } else {
                offset += 1
            }
        }
        return matches
    }
}
