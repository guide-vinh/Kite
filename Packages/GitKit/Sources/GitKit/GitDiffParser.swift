import CoreKit
import Foundation

/// Parses the patch git prints for ONE file (`git diff --no-color ... -- <path>`). Pure: no I/O, no logging.
///
/// - empty input → `.noChanges`;
/// - `diff --cc` / `diff --combined` (a conflicted path) → `.unmerged`;
/// - exactly one `diff --git` section: extended header (`DiffHeader`), then hunks (`DiffHunkHeader`, `DiffHunkBody`);
/// - a second file section, a truncated hunk or an unknown line → `.parseFailed`;
/// - more than `maxLines` hunk lines → `.tooLarge`.
/// Paths are never read from the patch: the request that produced it carries them.
public struct GitDiffParser: Sendable {
    static let lineTerminator = UInt8(ascii: "\n")
    static let sectionPrefix = Array("diff --git ".utf8)
    static let combinedPrefixes = ["diff --cc ", "diff --combined "].map { Array($0.utf8) }
    /// Any `diff ` line after the first one starts another file section.
    static let anySectionPrefix = Array("diff ".utf8)

    private let maxLines: Int

    public init(maxLines: Int = GitKitLimits.diffMaxLines) {
        self.maxLines = maxLines
    }

    public func parse(_ data: Data) throws(GitError) -> GitDiffResult {
        let bytes = [UInt8](data)
        guard let last = bytes.last else { return .noChanges }
        guard last == Self.lineTerminator else { throw .parseFailed(detail: "diff not newline-terminated") }
        let lines = bytes.dropLast().split(separator: Self.lineTerminator, omittingEmptySubsequences: false)
        if Self.combinedPrefixes.contains(where: { lines[0].starts(with: $0) }) {
            return .unmerged
        }
        guard lines[0].starts(with: Self.sectionPrefix) else { throw .parseFailed(detail: "missing diff --git") }
        var index = 1
        var header = DiffHeader()
        while index < lines.endIndex, !lines[index].starts(with: DiffHunkHeader.prefix) {
            guard !lines[index].starts(with: Self.anySectionPrefix) else {
                throw .parseFailed(detail: "more than one file section")
            }
            try header.apply(lines[index])
            index += 1
        }
        guard let hunks = try hunks(lines, from: index) else { return .tooLarge }
        return .diff(header.fileDiff(hunks: hunks))
    }

    /// Every hunk from `start` to the end; `nil` when more than `maxLines` lines were read.
    private func hunks(_ lines: [ArraySlice<UInt8>], from start: Int) throws(GitError) -> [GitDiffHunk]? {
        var hunks: [GitDiffHunk] = []
        var lineCount = 0
        var index = start
        while index < lines.endIndex {
            guard lines[index].starts(with: DiffHunkHeader.prefix) else {
                let isSection = lines[index].starts(with: Self.anySectionPrefix)
                throw .parseFailed(detail: isSection ? "more than one file section" : "unexpected line after hunk")
            }
            let header = try DiffHunkHeader(lines[index])
            index += 1
            let hunk = try DiffHunkBody.read(header, from: lines, index: &index)
            lineCount += hunk.lines.count
            guard lineCount <= maxLines else { return nil }
            hunks.append(hunk)
        }
        return hunks
    }
}
