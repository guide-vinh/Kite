import CoreKit

/// Splits raw `-z` output into entries and entries into fields. Pure byte operations.
enum PorcelainV2Framing {
    typealias Bytes = ArraySlice<UInt8>

    /// Splits NUL-terminated entries. Non-empty input must end with NUL; empty entries are rejected.
    static func entries(_ bytes: [UInt8]) throws(GitError) -> [Bytes] {
        guard let last = bytes.last else { return [] }
        guard last == PorcelainV2.entryTerminator else {
            throw .parseFailed(detail: "missing trailing NUL")
        }
        let parts = bytes.dropLast().split(
            separator: PorcelainV2.entryTerminator,
            omittingEmptySubsequences: false
        )
        guard parts.allSatisfy({ !$0.isEmpty }) else {
            throw .parseFailed(detail: "empty entry")
        }
        return parts
    }

    /// Splits an entry into exactly `count` space-separated fields; the last field takes the rest
    /// of the entry (so it may contain spaces) and must not be empty.
    static func fields(_ entry: Bytes, count: Int) throws(GitError) -> [Bytes] {
        let parts = entry.split(
            separator: PorcelainV2.fieldSeparator,
            maxSplits: count - 1,
            omittingEmptySubsequences: false
        )
        guard parts.count == count, let rest = parts.last, !rest.isEmpty else {
            throw .parseFailed(detail: "too few fields")
        }
        return parts
    }

    /// Decodes bytes as UTF-8 without any lossy replacement or unescaping. Used for headers, which must be valid
    /// UTF-8; paths are not decoded here (see `StatusRecordParser`).
    static func string(_ bytes: Bytes) throws(GitError) -> String {
        guard let text = String(bytes: bytes, encoding: .utf8) else {
            throw .parseFailed(detail: "invalid UTF-8")
        }
        return text
    }
}
