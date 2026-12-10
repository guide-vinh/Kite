import CoreKit

/// One line of an Edit's small diff.
struct ChatDiffLine: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case added
        case removed
        case context
        /// Between two hunks: the new hunk's first line numbers.
        case hunkHeader
    }

    let kind: Kind
    let text: String
}

/// An Edit's patch as the lines an expanded tool row draws (CHATVIEW, design §5): hunks in order, a header line
/// between hunks, at most `limit` lines. Pure.
enum ChatDiffLines {
    static func lines(of patch: ChatEditPatch, limit: Int) -> (lines: [ChatDiffLine], isCut: Bool) {
        var lines: [ChatDiffLine] = []
        for (index, hunk) in patch.hunks.enumerated() {
            if index > 0 {
                lines.append(ChatDiffLine(
                    kind: .hunkHeader,
                    text: "@@ -\(hunk.oldStart),\(hunk.oldLines) +\(hunk.newStart),\(hunk.newLines) @@"
                ))
            }
            lines += hunk.lines.map(line)
        }
        let isCut = lines.count > limit || patch.isTruncated
        return (Array(lines.prefix(limit)), isCut)
    }

    /// Lines added and removed across the patch.
    static func counts(of patch: ChatEditPatch) -> (added: Int, removed: Int) {
        let all = patch.hunks.flatMap(\.lines)
        return (all.filter { $0.hasPrefix("+") }.count, all.filter { $0.hasPrefix("-") }.count)
    }

    private static func line(_ text: String) -> ChatDiffLine {
        let body = String(text.dropFirst())
        switch text.first {
        case "+": return ChatDiffLine(kind: .added, text: body)
        case "-": return ChatDiffLine(kind: .removed, text: body)
        case " ": return ChatDiffLine(kind: .context, text: body)
        default: return ChatDiffLine(kind: .context, text: text)
        }
    }
}
