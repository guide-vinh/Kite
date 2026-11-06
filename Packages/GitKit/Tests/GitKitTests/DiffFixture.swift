import CoreKit
import Foundation
import GitKit

/// Hand-written `git diff` patches for parser tests: each line is terminated by `\n`.
enum DiffFixture {
    static let header = [
        "diff --git a/f.txt b/f.txt",
        "index 1111111..2222222 100644",
        "--- a/f.txt",
        "+++ b/f.txt",
    ]

    static func data(_ lines: [String]) -> Data {
        Data(lines.map { $0 + "\n" }.joined().utf8)
    }

    static func parse(_ lines: [String], maxLines: Int = GitKitLimits.diffMaxLines) throws -> GitDiffResult {
        try GitDiffParser(maxLines: maxLines).parse(data(lines))
    }

    /// The parsed file diff, or `nil` when the result is not `.diff`.
    static func fileDiff(_ lines: [String]) throws -> GitFileDiff? {
        guard case let .diff(diff) = try parse(lines) else { return nil }
        return diff
    }

    static func context(_ text: String, _ old: Int, _ new: Int) -> GitDiffLine {
        GitDiffLine(kind: .context, text: text, oldLineNumber: old, newLineNumber: new)
    }

    static func deletion(_ text: String, _ old: Int) -> GitDiffLine {
        GitDiffLine(kind: .deletion, text: text, oldLineNumber: old, newLineNumber: nil)
    }

    static func addition(_ text: String, _ new: Int) -> GitDiffLine {
        GitDiffLine(kind: .addition, text: text, oldLineNumber: nil, newLineNumber: new)
    }
}
