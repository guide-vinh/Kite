import Foundation

/// The lines of a JSON Lines chunk, decoded leniently (step 52): a malformed or truncated line (the tool may be
/// writing it) is skipped and counted, never thrown on. Pure.
struct JSONLinesDecoding<Entry: Decodable> {
    let entries: [Entry]
    let skipped: Int

    private static var newline: UInt8 {
        UInt8(ascii: "\n")
    }

    /// `dropsFirstLine`: the chunk starts inside a line (a tail), so its first line is partial and not decoded.
    init(_ data: Data, dropsFirstLine: Bool) {
        var lines = data.split(separator: Self.newline, omittingEmptySubsequences: false)
        if dropsFirstLine, !lines.isEmpty {
            lines.removeFirst()
        }
        let decoder = JSONDecoder()
        var entries: [Entry] = []
        var skipped = 0
        for line in lines where !line.isEmpty {
            // `try?`: a line that does not decode is skipped by design; it is counted for the log.
            if let entry = try? decoder.decode(Entry.self, from: Data(line)) {
                entries.append(entry)
            } else {
                skipped += 1
            }
        }
        self.entries = entries
        self.skipped = skipped
    }
}
