import CoreKit

/// Parses `git diff-tree -r -z --name-status` output. Pure.
///
/// Each record is a status field followed by its paths, every field NUL-terminated (`-z`: paths are never quoted):
/// `A`/`M`/`D`/`T` + one path, `R<score>`/`C<score>` + the source path and then the destination path. The score is
/// 0–3 digits after `R`/`C`; `M` may carry a dissimilarity score (`-B`), which is accepted and ignored. Paths are kept
/// as exact bytes (they may be non-UTF-8). Any other letter, a missing path or a missing trailing NUL → `.parseFailed`.
enum GitNameStatusParser {
    /// The most digits a similarity score has (`R100`).
    static let maxScoreDigits = 3

    static func parse(_ bytes: [UInt8]) throws(GitError) -> [GitSessionChange] {
        let fields = try PorcelainV2Framing.entries(bytes)
        var changes: [GitSessionChange] = []
        var index = fields.startIndex
        while index < fields.endIndex {
            let kind = try kind(of: fields[index])
            let pathCount = kind == .renamed || kind == .copied ? 2 : 1
            guard fields.endIndex - index > pathCount else {
                throw .parseFailed(detail: "name-status record without its paths")
            }
            let first = GitRepositoryPath(bytes: Array(fields[index + 1]))
            if pathCount == 2 {
                let second = GitRepositoryPath(bytes: Array(fields[index + 2]))
                changes.append(GitSessionChange(path: second, originalPath: first, kind: kind))
            } else {
                changes.append(GitSessionChange(path: first, kind: kind))
            }
            index += 1 + pathCount
        }
        return changes
    }

    /// The kind named by a status field: one letter, then only digits (at most `maxScoreDigits`).
    static func kind(of field: ArraySlice<UInt8>) throws(GitError) -> GitSessionChangeKind {
        guard let letter = field.first else {
            throw .parseFailed(detail: "empty name-status field")
        }
        let score = field.dropFirst()
        guard score.count <= maxScoreDigits, score.allSatisfy(isDigit) else {
            throw .parseFailed(detail: "name-status score")
        }
        switch letter {
        case UInt8(ascii: "A"): return .added
        case UInt8(ascii: "M"): return .modified
        case UInt8(ascii: "D"): return .deleted
        case UInt8(ascii: "T"): return .typeChanged
        case UInt8(ascii: "R"): return .renamed
        case UInt8(ascii: "C"): return .copied
        default: throw .parseFailed(detail: "name-status letter")
        }
    }

    private static func isDigit(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "0") ... UInt8(ascii: "9")).contains(byte)
    }
}
