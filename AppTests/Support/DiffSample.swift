import CoreKit
import Foundation

/// Patches for the diff tests and renders.
enum DiffSample {
    static func line(_ kind: GitDiffLineKind, _ text: String, old: Int?, new: Int?) -> GitDiffLine {
        GitDiffLine(kind: kind, text: text, oldLineNumber: old, newLineNumber: new)
    }

    /// `count` lines in hunks of `perHunk`, every third one added.
    static func hunks(lines count: Int, perHunk: Int = 100) -> [GitDiffHunk] {
        stride(from: 0, to: count, by: perHunk).map { start in
            let lines = (start ..< min(start + perHunk, count)).map { index -> GitDiffLine in
                let kind: GitDiffLineKind = index % 3 == 0 ? .addition : .context
                let text = "    let value\(index) = compute(\(index), \"text\") // line \(index)"
                return line(kind, text, old: kind == .addition ? nil : index + 1, new: index + 1)
            }
            return GitDiffHunk(
                oldStart: start + 1, oldCount: lines.count, newStart: start + 1, newCount: lines.count,
                heading: "func sample()", lines: lines
            )
        }
    }

    static func modified(_ hunks: [GitDiffHunk]) -> GitDiffResult {
        .diff(GitFileDiff(change: .modified, hunks: hunks))
    }

    static let oneLine = modified([GitDiffHunk(
        oldStart: 1, oldCount: 1, newStart: 1, newCount: 1, heading: "",
        lines: [line(.deletion, "old", old: 1, new: nil), line(.addition, "new", old: nil, new: 1)]
    )])

    static let otherLine = modified([GitDiffHunk(
        oldStart: 1, oldCount: 1, newStart: 1, newCount: 1, heading: "",
        lines: [line(.deletion, "before", old: 1, new: nil), line(.addition, "after", old: nil, new: 1)]
    )])
}
