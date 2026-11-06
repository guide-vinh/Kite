import CoreKit
import Foundation

/// Parses the patch git prints for ONE file (`git diff --no-color ... -- <path>`). Pure: no I/O, no logging.
///
/// - empty input → `.noChanges`;
/// - `diff --cc` / `diff --combined` (a conflicted path) → `.unmerged`;
/// - one `diff --git` section: extended header (`DiffHeader`), then hunks (`DiffHunkHeader`, `DiffHunkBody`);
/// - exactly two sections, a `deleted file mode` one followed by a `new file mode` one whose object types differ
///   (git prints a file ↔ symlink change of one path that way) → one `.typeChanged` diff;
/// - any other multi-section output, a truncated hunk or an unknown line → `.parseFailed`;
/// - more than `maxLines` hunk lines (across sections) → `.tooLarge`.
/// Paths are never read from the patch: the request that produced it carries them.
public struct GitDiffParser: Sendable {
    static let lineTerminator = UInt8(ascii: "\n")
    static let sectionPrefix = Array("diff --git ".utf8)
    static let combinedPrefixes = ["diff --cc ", "diff --combined "].map { Array($0.utf8) }
    /// Any `diff ` line starts a file section (hunk lines start with ` `, `+`, `-` or `\`, or are empty, and hunk
    /// bodies are consumed by their counts).
    static let anySectionPrefix = Array("diff ".utf8)
    /// A type change (delete + add section) is the most sections one path's patch may have.
    static let maxSections = 2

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
        var sections: [GitFileDiff] = []
        var index = 0
        var lineCount = 0
        while index < lines.endIndex {
            guard sections.count < Self.maxSections else { throw .parseFailed(detail: "more than two file sections") }
            guard let section = try section(lines, index: &index, lineCount: &lineCount) else { return .tooLarge }
            sections.append(section)
        }
        return try .diff(Self.single(sections))
    }

    /// The file section starting at `index` (which must be a `diff --git` line); `index` ends on the next section or
    /// at the end. `nil` when the hunk lines read so far (`lineCount`, across sections) exceed `maxLines`.
    private func section(
        _ lines: [ArraySlice<UInt8>],
        index: inout Int,
        lineCount: inout Int
    ) throws(GitError) -> GitFileDiff? {
        guard lines[index].starts(with: Self.sectionPrefix) else { throw .parseFailed(detail: "missing diff --git") }
        index += 1
        var header = DiffHeader()
        while index < lines.endIndex, !lines[index].starts(with: DiffHunkHeader.prefix),
              !lines[index].starts(with: Self.anySectionPrefix)
        {
            try header.apply(lines[index])
            index += 1
        }
        var hunks: [GitDiffHunk] = []
        while index < lines.endIndex, !lines[index].starts(with: Self.anySectionPrefix) {
            guard lines[index].starts(with: DiffHunkHeader.prefix) else {
                throw .parseFailed(detail: "unexpected line after hunk")
            }
            let hunkHeader = try DiffHunkHeader(lines[index])
            index += 1
            let hunk = try DiffHunkBody.read(hunkHeader, from: lines, index: &index)
            lineCount += hunk.lines.count
            guard lineCount <= maxLines else { return nil }
            hunks.append(hunk)
        }
        return header.fileDiff(hunks: hunks)
    }

    /// The one diff the sections describe: a single section as is, or a `deleted file mode` section followed by a
    /// `new file mode` section of a different object type, merged into a type change. Anything else (e.g. an
    /// undetected rename's delete + add of two regular files) → `.parseFailed`.
    static func single(_ sections: [GitFileDiff]) throws(GitError) -> GitFileDiff {
        if sections.count == 1, let only = sections.first {
            return only
        }
        guard sections.count == maxSections, let deleted = sections.first, let added = sections.last,
              deleted.change == .deleted, added.change == .added,
              let oldMode = deleted.oldMode, let newMode = added.newMode,
              oldMode.prefix(DiffHeader.modeTypeLength) != newMode.prefix(DiffHeader.modeTypeLength)
        else {
            throw .parseFailed(detail: "more than one file section")
        }
        return GitFileDiff(
            change: .typeChanged, oldMode: oldMode, newMode: newMode,
            isBinary: deleted.isBinary || added.isBinary, hunks: deleted.hunks + added.hunks
        )
    }
}
