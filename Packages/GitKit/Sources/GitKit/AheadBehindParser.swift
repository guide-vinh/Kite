import CoreKit

/// Parses the value of a `# branch.ab +<ahead> -<behind>` header.
enum AheadBehindParser {
    static func parse(_ value: String) throws(GitError) -> GitAheadBehind {
        let parts = value.split(separator: " ", omittingEmptySubsequences: false)
        guard parts.count == PorcelainV2.aheadBehindFieldCount,
              let ahead = count(parts[0], marker: PorcelainV2.aheadMarker),
              let behind = count(parts[1], marker: PorcelainV2.behindMarker)
        else {
            throw .parseFailed(detail: "bad branch.ab")
        }
        return GitAheadBehind(ahead: ahead, behind: behind)
    }

    /// `marker` followed by one or more ASCII digits; `nil` otherwise.
    private static func count(_ field: Substring, marker: Character) -> Int? {
        guard field.first == marker else { return nil }
        let digits = field.dropFirst()
        guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return Int(digits)
    }
}
