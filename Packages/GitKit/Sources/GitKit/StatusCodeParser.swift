import CoreKit

/// Parses the `<XY>`, `<sub>` and `<X><score>` fields of `1`, `2` and `u` records.
enum StatusCodeParser {
    typealias Bytes = ArraySlice<UInt8>

    /// Returns the (index, worktree) statuses for an `<XY>` field.
    static func statuses(_ field: Bytes) throws(GitError) -> (index: GitFileStatus, worktree: GitFileStatus) {
        guard field.count == PorcelainV2.statusFieldLength,
              let first = field.first, let last = field.last
        else {
            throw .parseFailed(detail: "bad XY field")
        }
        return try (status(first), status(last))
    }

    /// `true` for `S<c><m><u>`, `false` for `N...`.
    static func isSubmodule(_ field: Bytes) throws(GitError) -> Bool {
        guard field.count == PorcelainV2.submoduleFieldLength, let marker = field.first else {
            throw .parseFailed(detail: "bad submodule field")
        }
        switch marker {
        case PorcelainV2.submoduleMarker: return true
        case PorcelainV2.notSubmoduleMarker: return false
        default: throw .parseFailed(detail: "bad submodule field")
        }
    }

    /// Validates `<X><score>` (e.g. `R100`, `C75`): `R` or `C` followed by one or more ASCII digits
    /// whose value is a similarity percentage (0...100). The score itself is not used.
    static func validateScore(_ field: Bytes) throws(GitError) {
        guard let marker = field.first,
              marker == PorcelainV2.renameScoreMarker || marker == PorcelainV2.copyScoreMarker
        else {
            throw .parseFailed(detail: "bad rename score")
        }
        let digits = field.dropFirst()
        // `Int(_:)` alone would also accept a sign (`R-1`, `R+5`), so require ASCII digits first.
        guard !digits.isEmpty,
              digits.allSatisfy({ PorcelainV2.scoreDigits.contains($0) }),
              let score = Int(String(decoding: digits, as: UTF8.self)),
              score <= PorcelainV2.maxSimilarityScore
        else {
            throw .parseFailed(detail: "bad rename score")
        }
    }

    private static func status(_ code: UInt8) throws(GitError) -> GitFileStatus {
        switch code {
        case UInt8(ascii: "."): .unmodified
        case UInt8(ascii: "M"): .modified
        case UInt8(ascii: "T"): .typeChanged
        case UInt8(ascii: "A"): .added
        case UInt8(ascii: "D"): .deleted
        case UInt8(ascii: "R"): .renamed
        case UInt8(ascii: "C"): .copied
        case UInt8(ascii: "U"): .updatedButUnmerged
        default: throw .parseFailed(detail: "bad XY character")
        }
    }
}
