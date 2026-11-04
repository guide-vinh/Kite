/// Plain byte-sequence search over raw terminal output (which is not always valid UTF-8).
enum ByteSearch {
    /// True when `needle` occurs in `haystack` starting exactly at `offset`.
    static func matches(_ needle: [UInt8], in haystack: [UInt8], at offset: Int) -> Bool {
        guard !needle.isEmpty, offset >= 0, offset + needle.count <= haystack.count else {
            return false
        }
        for (position, byte) in needle.enumerated() where haystack[offset + position] != byte {
            return false
        }
        return true
    }

    /// The end offset of the first occurrence of `needle` at or after `start`, or `nil`.
    static func endOfFirstMatch(of needle: [UInt8], in haystack: [UInt8], from start: Int = 0) -> Int? {
        guard !needle.isEmpty, haystack.count >= needle.count, start <= haystack.count - needle.count else {
            return nil
        }
        for offset in max(0, start) ... (haystack.count - needle.count)
            where matches(needle, in: haystack, at: offset)
        {
            return offset + needle.count
        }
        return nil
    }

    static func contains(_ needle: [UInt8], in haystack: [UInt8]) -> Bool {
        endOfFirstMatch(of: needle, in: haystack) != nil
    }
}
